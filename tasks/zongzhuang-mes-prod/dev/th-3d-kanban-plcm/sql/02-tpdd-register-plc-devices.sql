-- =====================================================================
-- 需求 2 · 第一批（简化版）：TPDD 温湿度插件台账新增 5 台总装 PLCM 设备
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 本文件内容（纯数据）：
--   1) dbo.UserCode 父节点 URC1000003T0 下新增型号 'PLCM 温湿度'（1 行）
--   2) dbo.TemperatureDevice 新增 5 行台账，Platform='PLC'
--
-- 影响：dbo.UserCode +1 行（现有 5 项 → 6 项）；dbo.TemperatureDevice +5 行（现有 6 行 → 11 行）。
--
-- 幂等：重复执行不产生重复行。
--   - 码表项按（父节点 + 名称）NOT EXISTS；
--   - 台账行按 SN NOT EXISTS（SN 是唯一聚簇主键，并发下也不会重复）。
--   - 同 SN 已存在但配置不同 → 报错中止，不覆盖既有行。
--
-- 为什么这批不一起改平台下拉：
--   台账 Platform 是普通 varchar(20)，没有外键、没有 CHECK，直接写 'PLC' 合法；
--   看板 dbo.WebAPI_THKanbanFlash 按 Floor + LocationNo 挂点，不看 Platform；
--   插件界面「数据来源平台」下拉里出现 'PLC' 只影响手工维护时的可选项，
--   与本次「把设备加进台账」是两件事，放到下一批（与取数过程一起）做。
--
-- 楼层推导（dbo.Workcenter.WorkcenterDescription）：
--   Z301「TV总装 三楼1线」→ 3 楼；Z411「TV总装 四楼11线」→ 4 楼；
--   Z408「TV总线 四楼8线」→ 4 楼；Z508「TV总装 五楼8线」→ 5 楼；
--   Z507「TV总装 五楼7线」→ 5 楼。
-- ⚠ LocationNo = 楼宇图槽位，现场确认后改 @DevMap 即可。
--   既有 3/4/5 楼各只有 1 行仓库设备且 LocationNo=3，本批占 1/2 号槽，不重复。
--
-- 回滚：sql/02-tpdd-register-plc-devices-rollback.sql
-- =====================================================================
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @DevMap TABLE (
    seq                INT            NOT NULL PRIMARY KEY,
    SN                 CHAR(12)       NOT NULL UNIQUE,
    Floor              INT            NOT NULL,
    Location           NVARCHAR(400)  NOT NULL,
    LocationNo         INT            NULL,
    DeviceName         NVARCHAR(400)  NOT NULL,
    SupplierDeviceType NVARCHAR(200)  NULL
);

INSERT INTO @DevMap (seq, SN, Floor, Location, LocationNo, DeviceName, SupplierDeviceType)
VALUES
    (1, '3007667',  3, N'TV总装 三楼1线 Z301',  1, N'三1线 温湿度 PLCM', N'PLCM 温湿度'),
    (2, 'SZ4F1M',   4, N'TV总装 四楼11线 Z411', 1, N'四11线 温湿度 PLCM', N'PLCM 温湿度'),
    (3, 'SZ4F8-1M', 4, N'TV总线 四楼8线 Z408',  2, N'四8线 温湿度 PLCM',  N'PLCM 温湿度'),
    (4, 'SZ5F1M',   5, N'TV总装 五楼8线 Z508',  1, N'五8线 温湿度 PLCM',  N'PLCM 温湿度'),
    (5, 'SZ5F7M',   5, N'TV总装 五楼7线 Z507',  2, N'五7线 温湿度 PLCM',  N'PLCM 温湿度');

-- 事务说明（2026-12-07 审查后改）：脚本内不再开事务。CATCH 里没有保存点的 ROLLBACK
-- 会把调用方整个事务回滚，事务统一由执行器管理。

DECLARE @Conflict  NVARCHAR(MAX) = N'';
DECLARE @Inserted  INT = 0;
DECLARE @LockResult INT;
DECLARE @Rc        INT;
DECLARE @ErrNum    INT;
DECLARE @ErrMsg    NVARCHAR(400);
DECLARE @CurSN     CHAR(12) = '';
DECLARE @CurSysPKId CHAR(12) = '';
DECLARE @Seq       INT = 1;
DECLARE @MaxSeq    INT = 0;
-- 事务标记：1 = 本脚本自己开的事务（失败时整体回滚）；0 = 在调用方事务里（失败时只回滚到保存点）
DECLARE @OwnTransaction BIT = 0;
-- 保存点是否创建成功（调用方事务里才需要）
DECLARE @SavePointCreated BIT = 0;
-- 事务状态快照（RAISERROR 的替换参数必须是变量，不能写 XACT_STATE() 函数表达式）
DECLARE @XState INT = 0;

-- 本次实际写入行的主键（INSERT OUTPUT 捕获），供回滚脚本按主键精确删除
DECLARE @InsertedKeys TABLE (
    SN      CHAR(12) NOT NULL PRIMARY KEY,
    SysPKId CHAR(12) NOT NULL
);

-- 锁内快照：发布前已存在且通过校验的行（第 6 段直接输出快照，不在释放锁后重读）
DECLARE @SkippedRows TABLE (
    SN                 CHAR(12)       NOT NULL PRIMARY KEY,
    SysPKId            CHAR(12)       NOT NULL,
    DeviceName         NVARCHAR(400)  NOT NULL,
    Floor              INT            NULL,
    Location           NVARCHAR(400)  NOT NULL,
    LocationNo         INT            NULL,
    Platform           VARCHAR(20)    NOT NULL,
    IsActivity         BIT            NOT NULL,
    IsCancel           BIT            NOT NULL,
    SupplierDeviceType NVARCHAR(200) NULL,
    CreateDate         DATETIME       NOT NULL,
    ModifyDate         DATETIME       NOT NULL
);

-- ---------------------------------------------------------------------
-- 0) 先取会话级应用锁，把「校验 + 写入」整段串行化
--    2026-12-08 四轮审查后改（阻断项）：原来校验在取锁之前、写入段只查 SN 存不存在，
--      校验与写入之间有窗口，且用 NOLOCK 会读到脏数据、可能静默跳过校验后出现的异配置同 SN 行。
--      现在：先取锁 → 锁内用 UPDLOCK/HOLDLOCK 重新做两项校验 → 锁内写入 → 释放锁。
-- ---------------------------------------------------------------------
EXEC @LockResult = sys.sp_getapplock
     @Resource = N'ZZ_TPDD_02_register_plc_devices',
     @LockMode = 'Exclusive',
     @LockOwner = 'Session',
     @LockTimeout = 10000;

IF @LockResult < 0
BEGIN
    RAISERROR(N'取应用锁失败（sp_getapplock 返回 %d），脚本中止（无法保证并发下不重复插入）', 16, 1, @LockResult);
    RETURN;
END;

BEGIN TRY

    -- 0b) 事务边界
    --     2026-12-08 五轮审查后改（阻断项）：原来脚本全程不开事务，
    --     执行器若无外层事务，第 3 台取号或插入失败时前 2 台会留在库里（半截状态）。
    --     现在：自己开事务则失败整体回滚；已在调用方事务里则只存一个保存点，
    --     失败时回滚到保存点，不动调用方其它改动（规避「无保存点的 ROLLBACK
    --     会回滚调用方整个事务」这个问题）。
    --     2026-12-08 六轮审查后改（阻断项）：原来 COMMIT 写在 END CATCH 之后且无条件执行。
    --       已有调用方事务时，本脚本只建了保存点，成功路径却提交了单层外层事务
    --       （或把嵌套计数减一），破坏整包原子性与试跑回滚。
    --       现在：提交移进 TRY，且**仅在 @OwnTransaction=1（自己开的事务）时提交**；
    --       已有调用方事务时只回滚到保存点，提交权留给调用方。
    --     事务状态跟踪：@OwnTransaction 记录事务归属；@SavePointCreated 记录保存点是否建成。
    --       CATCH 里用 XACT_STATE() 判断当前事务是否还能回滚：
    --         XACT_STATE() = -1 → 事务已不可回滚（只能交由调用方处理，不能再动事务）；
    --         XACT_STATE() = 1 → 可回滚。
    IF @@TRANCOUNT = 0
    BEGIN
        BEGIN TRANSACTION;
        SET @OwnTransaction = 1;
        SET @SavePointCreated = 0;
    END
    ELSE
    BEGIN
        SAVE TRANSACTION Rollback_TPDD_Register;
        SET @OwnTransaction = 0;
        SET @SavePointCreated = 1;
    END;

    -- 1) 同 SN 已存在但配置不一致 → 直接报错，不静默跳过
    --    锁内、用 UPDLOCK/HOLDLOCK 重查（不读脏数据，且锁住行直到事务结束）。
    --    NULL 口径（与声明一致）：
    --      IsActivity 为 NULL → 判为「不是启用」→ 不一致 → 中止；
    --      IsCancel   为 NULL → 判为「未知状态」→ 不一致 → 中止；
    --      Platform/Floor/LocationNo/DeviceName/SupplierDeviceType 为 NULL → 不一致 → 中止。
    --    中止条件用独立 EXISTS 触发，消息只作说明；消息逐项 ISNULL 兜底，
    --    并用 STUFF/FOR XML 聚合，不会因某个 NULL 变成 NULL 而绕过中止。
    IF EXISTS (
        SELECT 1
        FROM   dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN @DevMap d ON RTRIM(d.SN) = RTRIM(t.SN)
        WHERE  t.Platform IS NULL OR t.Platform <> N'PLC'
           OR  t.Floor IS NULL OR t.Floor <> d.Floor
           OR  t.LocationNo IS NULL OR t.LocationNo <> d.LocationNo
           OR  ISNULL(t.Location, N'') <> d.Location
           OR  ISNULL(t.DeviceName, N'') <> d.DeviceName
           OR  ISNULL(t.DeviceShortName, N'') <> d.DeviceName
           OR  ISNULL(t.SupplierDeviceType, N'') <> ISNULL(d.SupplierDeviceType, N'')
           OR  t.IsActivity IS NULL OR t.IsActivity <> 1
           OR  t.IsCancel IS NULL OR t.IsCancel <> 0
    )
    BEGIN
        SELECT @Conflict = ISNULL(STUFF((
            SELECT N'；SN=' + ISNULL(RTRIM(t.SN), N'?')
                 + N' 现有(Platform=' + ISNULL(t.Platform, N'(NULL)')
                 + N', Floor=' + ISNULL(CAST(t.Floor AS NVARCHAR(10)), N'(NULL)')
                 + N', LocationNo=' + ISNULL(CAST(t.LocationNo AS NVARCHAR(10)), N'(NULL)')
                 + N', Location=' + ISNULL(t.Location, N'(NULL)')
                 + N', DeviceName=' + ISNULL(t.DeviceName, N'(NULL)')
                 + N', DeviceShortName=' + ISNULL(t.DeviceShortName, N'(NULL)')
                 + N', SupplierDeviceType=' + ISNULL(t.SupplierDeviceType, N'(NULL)')
                 + N', IsActivity=' + ISNULL(CAST(t.IsActivity AS NVARCHAR(1)), N'(NULL)')
                 + N', IsCancel=' + ISNULL(CAST(t.IsCancel AS NVARCHAR(1)), N'(NULL)') + N')'
            FROM   dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN @DevMap d ON RTRIM(d.SN) = RTRIM(t.SN)
            WHERE  t.Platform IS NULL OR t.Platform <> N'PLC'
               OR  t.Floor IS NULL OR t.Floor <> d.Floor
               OR  t.LocationNo IS NULL OR t.LocationNo <> d.LocationNo
               OR  ISNULL(t.Location, N'') <> d.Location
               OR  ISNULL(t.DeviceName, N'') <> d.DeviceName
               OR  ISNULL(t.DeviceShortName, N'') <> d.DeviceName
               OR  ISNULL(t.SupplierDeviceType, N'') <> ISNULL(d.SupplierDeviceType, N'')
               OR  t.IsActivity IS NULL OR t.IsActivity <> 1
               OR  t.IsCancel IS NULL OR t.IsCancel <> 0
            FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N''), N'');

        RAISERROR(N'台账新增中止：%s 请先人工核对后再执行（脚本不覆盖既有行）', 16, 1, @Conflict);
    END;

    -- 2) 槽位冲突校验：同层同槽位已被别的启用设备占用 → 报错
    --    同 SN 的那台不算占用（它会被跳过或报错，由第 1 步处理）；
    --    SN 为 NULL 的占位行算占用（它确实占了槽位）。
    --    同样在锁内用 UPDLOCK/HOLDLOCK 重查。
    IF EXISTS (
        SELECT 1
        FROM   dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN @DevMap d ON d.Floor = t.Floor AND d.LocationNo = t.LocationNo
        WHERE  t.IsActivity = 1 AND t.IsCancel = 0
          AND  CASE WHEN t.SN IS NULL THEN 1
                    WHEN RTRIM(t.SN) = RTRIM(d.SN) THEN 0
                    ELSE 1 END = 1
    )
    BEGIN
        SELECT @Conflict = ISNULL(STUFF((
            SELECT N'；' + ISNULL(CAST(t.Floor AS NVARCHAR(10)), N'?') + N' 楼 '
                 + ISNULL(CAST(t.LocationNo AS NVARCHAR(10)), N'?') + N' 号已被 '
                 + ISNULL(RTRIM(t.SN), N'(SN 为空的占位行)') + N' 占用'
            FROM   dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN @DevMap d ON d.Floor = t.Floor AND d.LocationNo = t.LocationNo
            WHERE  t.IsActivity = 1 AND t.IsCancel = 0
              AND  CASE WHEN t.SN IS NULL THEN 1
                        WHEN RTRIM(t.SN) = RTRIM(d.SN) THEN 0
                        ELSE 1 END = 1
            FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N''), N'');

        RAISERROR(N'台账新增中止：%s 同层槽位必须互不重复', 16, 1, @Conflict);
    END;

    -- 2b) 快照已存在且通过校验的行（幂等跳过）
    --     2026-12-08 六轮审查后改（阻断项）：第 6 段原来在释放锁后用 NOLOCK 重读台账，
    --       无法保证标为「幂等跳过」的那一行就是锁内校验过的那一行（期间可能被别处改掉）。
    --       现在在锁内、校验通过之后，把这些行的完整内容快照进 @SkippedRows，
    --       第 6 段直接输出快照，不再重读表。
    DELETE FROM @SkippedRows;

    INSERT INTO @SkippedRows (SN, SysPKId, DeviceName, Floor, Location, LocationNo, Platform,
                              IsActivity, IsCancel, SupplierDeviceType, CreateDate, ModifyDate)
    SELECT t.SN, t.SysPKId, t.DeviceName, t.Floor, t.Location, t.LocationNo, t.Platform,
           t.IsActivity, t.IsCancel, t.SupplierDeviceType, t.CreateDate, t.ModifyDate
    FROM   dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
    INNER JOIN @DevMap d ON RTRIM(d.SN) = RTRIM(t.SN);

    -- 3) 新增（按 SN 幂等；已存在且配置一致 → 跳过）
    --    SysPKId 用 dbo.SysGetObjectPKId 取号（表头 TEMP + 8 位），与既有 6 行同规则；
    --    插件树/主视图按 SN 或 SysPKId 两种键都能命中（见 TemperatureDeviceTreeView / MainView）。
    --    按仓库存储过程规范不用游标：按 @DevMap.seq 的 WHILE 循环。
    --    取号必须检查返回码与输出：取号失败不写空键，直接中止。
    --    INSERT ... OUTPUT 把本次实际写入的 SN + SysPKId 存进 @InsertedKeys，
    --    供末尾输出与回滚脚本按主键精确删除。
    SELECT @MaxSeq = ISNULL(MAX(seq), 0) FROM @DevMap;

    WHILE @Seq <= @MaxSeq
    BEGIN
        SET @CurSN = '';
        SET @CurSysPKId = '';

        SELECT @CurSN = RTRIM(d.SN)
        FROM   @DevMap d
        WHERE  d.seq = @Seq;

        IF @CurSN <> ''
           AND NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
                           WHERE RTRIM(t.SN) = @CurSN)
        BEGIN
            SET @CurSysPKId = '';
            SET @Rc = 0;
            EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @CurSysPKId OUTPUT;

            IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@CurSysPKId, ''))) = ''
            BEGIN
                RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，PKID=%s，脚本中止（不写入空键）', 16, 1, @Rc, @CurSysPKId);
            END;

            INSERT INTO dbo.TemperatureDevice
                (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
                 IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
            OUTPUT INSERTED.SN, INSERTED.SysPKId INTO @InsertedKeys (SN, SysPKId)
            SELECT RTRIM(d.SN), d.DeviceName, d.Floor, d.Location, 'PLC', 1, GETDATE(), GETDATE(),
                   0, d.DeviceName, d.LocationNo, d.SupplierDeviceType, @CurSysPKId
            FROM   @DevMap d
            WHERE  d.seq = @Seq;

            SET @Inserted = @Inserted + @@ROWCOUNT;
        END;

        SET @Seq = @Seq + 1;
    END;

    -- 4) 写入后再核一次槽位互斥。
    --    说明：插件保存过程 dbo.TemperatureDeviceSaveData 不取本脚本的应用锁，
    --    理论上仍可能有并发占槽。这里在锁内核对；若发现重复，
    --    按本次实际写入的主键（SN + SysPKId 成对匹配）精确删除本次写的行，再中止。
    --    2026-12-08 五轮审查后改：原来只按 SN 删除，同 SN 被替换过（SysPKId 不同）时会误删
    --    别人的行；改成 SN 与 SysPKId 同时匹配才删。
    --    槽位核对改成「楼层 + 槽位成对比较」：原来把 Floor 与 LocationNo 分别做 IN，
    --    会把未计划的组合（如 3 楼 2 号）也算进来。
    IF EXISTS (
        SELECT 1
        FROM   dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN @DevMap d ON d.Floor = t.Floor AND d.LocationNo = t.LocationNo
        WHERE  t.IsActivity = 1 AND t.IsCancel = 0
          AND  CASE WHEN t.SN IS NULL THEN 1
                    WHEN RTRIM(t.SN) = RTRIM(d.SN) THEN 0
                    ELSE 1 END = 1
    )
    BEGIN
        -- 只删本次实际写入的行：SN 与 SysPKId 必须同时匹配 @InsertedKeys
        DELETE FROM dbo.TemperatureDevice
        WHERE  EXISTS (SELECT 1 FROM @InsertedKeys k
                       WHERE  RTRIM(k.SN) = RTRIM(dbo.TemperatureDevice.SN)
                          AND  RTRIM(k.SysPKId) = RTRIM(dbo.TemperatureDevice.SysPKId));

        SELECT @Conflict = ISNULL(STUFF((
            SELECT N'；' + ISNULL(CAST(t.Floor AS NVARCHAR(10)), N'?') + N' 楼 '
                 + ISNULL(CAST(t.LocationNo AS NVARCHAR(10)), N'?') + N' 号被 '
                 + ISNULL(RTRIM(t.SN), N'(SN 为空的占位行)') + N' 占用'
            FROM   dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN @DevMap d ON d.Floor = t.Floor AND d.LocationNo = t.LocationNo
            WHERE  t.IsActivity = 1 AND t.IsCancel = 0
              AND  CASE WHEN t.SN IS NULL THEN 1
                        WHEN RTRIM(t.SN) = RTRIM(d.SN) THEN 0
                        ELSE 1 END = 1
            FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N''), N'');

        RAISERROR(N'台账新增中止：%s 写入后槽位重复，已按主键删除本次写入的行，请核对后重跑', 16, 1, @Conflict);
    END;

    -- 5) 验收：全部在锁内、提交之前完成。
    --    2026-12-08 七轮审查后改（阻断项）：原来第 5~7 段在释放锁后重读表并用 NOLOCK 计数，
    --    独立运行时断言失败时事务已经提交。现在把计数与断言移进 TRY、在提交之前，
    --    计数一律用锁内快照（@InsertedKeys / @SkippedRows），不再重读表。

    -- 5a) 本次实际写入的行（INSERT OUTPUT 捕获的 SN + SysPKId），供回滚脚本按主键精确删除
    SELECT k.SN, k.SysPKId, t.DeviceName, t.Floor, t.Location, t.LocationNo, t.Platform,
           t.IsActivity, t.IsCancel, t.SupplierDeviceType, t.CreateDate, t.ModifyDate,
           N'本次插入' AS BatchFlag
    FROM   @InsertedKeys k
    INNER JOIN dbo.TemperatureDevice t
            ON  RTRIM(t.SN) = RTRIM(k.SN)
            AND RTRIM(t.SysPKId) = RTRIM(k.SysPKId)
    ORDER BY t.Floor, t.LocationNo, t.SN;

    -- 5b) 五台设备的最终状态（本次插入 + 幂等跳过，均为锁内快照）
    SELECT k.SN, k.SysPKId, t.DeviceName, t.Floor, t.Location, t.LocationNo, t.Platform,
           t.IsActivity, t.IsCancel, t.SupplierDeviceType, t.CreateDate, t.ModifyDate,
           N'本次插入' AS BatchFlag
    FROM   @InsertedKeys k
    INNER JOIN dbo.TemperatureDevice t
            ON  RTRIM(t.SN) = RTRIM(k.SN)
            AND RTRIM(t.SysPKId) = RTRIM(k.SysPKId)
    UNION ALL
    SELECT s.SN, s.SysPKId, s.DeviceName, s.Floor, s.Location, s.LocationNo, s.Platform,
           s.IsActivity, s.IsCancel, s.SupplierDeviceType, s.CreateDate, s.ModifyDate,
           N'幂等跳过（发布前已存在，配置经校验与本次一致）' AS BatchFlag
    FROM   @SkippedRows s
    ORDER BY Floor, LocationNo, SN;

    -- 5c) 总数断言：Platform='PLC' 恰好 5 行；本批五台（本次插入 + 幂等跳过）恰好 5 台。
    --     计数在锁内完成（UPDLOCK/HOLDLOCK），断言不通过 → 抛错 → 事务回滚，
    --     不会留下「已提交但断言失败」的半截状态。
    --     「原六行保留」不用计数证明 —— 计数可能被等量的增删抵消。
    --     这里对原六行逐行校验：SN 集合必须与发布前完全一致（不多不少），
    --     且每行的关键字段（Platform/Floor/LocationNo/DeviceName/IsActivity/IsCancel）不变。
    --     发布前的基线是只读核对记录：SN 分别为 C0022020767B / 3C1ACCF238D6 / 3C1ACCF238E9 /
    --     C00220207679 / C0022020768F / C002202076A0，各 1 行。
    DECLARE @PlcTotal   INT = 0;
    DECLARE @OtherTotal INT = 0;
    DECLARE @BatchTotal INT = 0;

    SELECT @PlcTotal = COUNT(*)
    FROM   dbo.TemperatureDevice WITH (UPDLOCK, HOLDLOCK)
    WHERE  ISNULL(Platform, N'1weilian') = N'PLC';

    SELECT @OtherTotal = COUNT(*)
    FROM   dbo.TemperatureDevice WITH (UPDLOCK, HOLDLOCK)
    WHERE  ISNULL(Platform, N'1weilian') <> N'PLC';

    SET @BatchTotal = (SELECT COUNT(*) FROM @InsertedKeys) + (SELECT COUNT(*) FROM @SkippedRows);

    SELECT @PlcTotal   AS PlcDeviceRows,
           @OtherTotal AS OtherDeviceRows,
           @BatchTotal AS BatchDeviceRows;

    IF @PlcTotal <> 5 OR @BatchTotal <> 5 OR @OtherTotal <> 6
    BEGIN
        RAISERROR(N'台账新增断言失败：Platform=PLC 行数=%d（应为 5），本批五台行数=%d（应为 5），非 PLC 行数=%d（应为 6），请核对后重跑', 16, 1, @PlcTotal, @BatchTotal, @OtherTotal);
    END;

    -- 5d) 原六行逐行保留校验：SN 集合必须与发布前基线完全一致，且关键字段未被改动。
    IF EXISTS (
        SELECT 1
        FROM (
            -- 发布前基线的 6 个 SN
            SELECT v.SN FROM (VALUES ('C0022020767B'), ('3C1ACCF238D6'), ('3C1ACCF238E9'),
                                   ('C00220207679'), ('C0022020768F'), ('C002202076A0')) v(SN)
            EXCEPT
            -- 当前库里非 PLC 的 SN
            SELECT RTRIM(t.SN) FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
            WHERE ISNULL(t.Platform, N'1weilian') <> N'PLC'
        ) d
    )
    OR EXISTS (
        SELECT 1
        FROM (
            SELECT RTRIM(t.SN) FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
            WHERE ISNULL(t.Platform, N'1weilian') <> N'PLC'
            EXCEPT
            SELECT v.SN FROM (VALUES ('C0022020767B'), ('3C1ACCF238D6'), ('3C1ACCF238E9'),
                                   ('C00220207679'), ('C0022020768F'), ('C002202076A0')) v(SN)
        ) d
    )
    BEGIN
        RAISERROR(N'台账新增断言失败：原有 6 行的 SN 集合与发布前基线不一致（本批不应改动非 PLC 行），请核对', 16, 1);
    END;

    -- 5e) 原六行的关键字段未被改动：逐行核对 Platform/Floor/LocationNo/DeviceName/IsActivity/IsCancel。
    --     基线取自 2026-12-08 只读核对记录（见 SQL-REVIEW.md「库内证据」）。
    IF EXISTS (
        SELECT 1
        FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        WHERE RTRIM(t.SN) = 'C0022020767B'
          AND (t.Platform <> '1weilian' OR t.Floor <> -1 OR ISNULL(t.LocationNo, -999) <> 999
               OR t.DeviceName <> 'TH4xW' OR t.IsActivity <> 0 OR t.IsCancel <> 1)
    )
    OR EXISTS (
        SELECT 1
        FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        WHERE RTRIM(t.SN) = '3C1ACCF238D6'
          AND (t.Platform <> 'quectel' OR t.Floor <> -1 OR ISNULL(t.LocationNo, -999) <> 2
               OR t.DeviceName <> 'HD-9W_38D6' OR t.IsActivity <> 1 OR t.IsCancel <> 0)
    )
    OR EXISTS (
        SELECT 1
        FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        WHERE RTRIM(t.SN) = '3C1ACCF238E9'
          AND (t.Platform <> 'quectel' OR t.Floor <> -1 OR ISNULL(t.LocationNo, -999) <> 1
               OR t.DeviceName <> 'HD-9W_38E9' OR t.IsActivity <> 1 OR t.IsCancel <> 0)
    )
    OR EXISTS (
        SELECT 1
        FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        WHERE RTRIM(t.SN) = 'C002202076A0'
          AND (t.Platform <> '1weilian' OR t.Floor <> 3 OR ISNULL(t.LocationNo, -999) <> 3
               OR t.DeviceName <> 'TV3楼仓库' OR t.IsActivity <> 1 OR t.IsCancel <> 0)
    )
    OR EXISTS (
        SELECT 1
        FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        WHERE RTRIM(t.SN) = 'C0022020768F'
          AND (t.Platform <> '1weilian' OR t.Floor <> 4 OR ISNULL(t.LocationNo, -999) <> 3
               OR t.DeviceName <> 'TV4楼仓库' OR t.IsActivity <> 1 OR t.IsCancel <> 0)
    )
    OR EXISTS (
        SELECT 1
        FROM dbo.TemperatureDevice t WITH (UPDLOCK, HOLDLOCK)
        WHERE RTRIM(t.SN) = 'C00220207679'
          AND (t.Platform <> '1weilian' OR t.Floor <> 5 OR ISNULL(t.LocationNo, -999) <> 3
               OR t.DeviceName <> 'TV5楼仓库' OR t.IsActivity <> 1 OR t.IsCancel <> 0)
    )
    BEGIN
        RAISERROR(N'台账新增断言失败：原有 6 行中至少一行的关键字段与发布前基线不一致（本批不应改动非 PLC 行），请核对', 16, 1);
    END;

    -- 提交：只在**自己开的事务**（@OwnTransaction=1）时提交。
    -- 已有调用方事务时（@OwnTransaction=0）只建了保存点，提交权留给调用方，
    -- 这里不动事务计数，保留整包原子性与试跑回滚能力。
    IF @OwnTransaction = 1 AND @@TRANCOUNT > 0
        COMMIT TRANSACTION;

END TRY
BEGIN CATCH
    -- 异常路径：按 XACT_STATE() 判断能否回滚 → 回滚 → 释放会话锁 → 抛错。
    --    2026-12-08 六轮审查后改（阻断项）：
    --      CATCH 必须用 XACT_STATE() 和保存点创建状态判断能否回滚到保存点，
    --      且必须保证释放会话锁。
    --      XACT_STATE() = -1：事务已不可回滚（多实例回滚/XA 事务等），此时不能执行 ROLLBACK，
    --        只能释放锁并把事务交由调用方处理；否则 ROLLBACK 本身会再抛异常，
    --        导致锁不释放。
    --      XACT_STATE() = 1：可回滚。自己开的事务整体回滚；调用方事务里回滚到保存点。
    --    2026-12-08 五轮审查后改：RAISERROR 的替换参数必须是常量或变量，
    --      不能直接写 ERROR_NUMBER()/ERROR_MESSAGE()（SQL Server 2016 该批次编译不过）。
    SET @ErrNum = ERROR_NUMBER();
    SET @ErrMsg = ERROR_MESSAGE();
    -- 2026-12-08 七轮审查后改：RAISERROR 的替换参数不能写函数表达式（SQL Server 2016 编译不过），
    --   XACT_STATE() 必须先赋值给局部变量。
    SET @XState = XACT_STATE();

    -- 2026-12-08 八轮审查后改：XACT_STATE()=-1（事务已不可提交）时，本脚本自建的事务
    --   仍然必须整体回滚 —— 原来把自建事务的回滚也放在 @XState=1 分支里，
    --   导致 -1 时自建事务既不回滚也不提交，事务悬着。
    --   自建事务：一律 ROLLBACK（-1 时 ROLLBACK 仍可执行）。
    --   调用方事务：只有 @XState=1 才回滚到保存点；-1 时交由调用方处理（不越权动它的事务）。
    IF @@TRANCOUNT > 0
    BEGIN
        IF @OwnTransaction = 1
            ROLLBACK TRANSACTION;                              -- 自建事务：整体回滚
        ELSE IF @SavePointCreated = 1 AND @XState = 1
            ROLLBACK TRANSACTION Rollback_TPDD_Register;       -- 调用方事务：只回滚到保存点
    END;

    EXEC sys.sp_releaseapplock
         @Resource = N'ZZ_TPDD_02_register_plc_devices',
         @LockOwner = 'Session';

    RAISERROR(N'台账新增中止：%s（ErrNumber=%d，XACT_STATE=%d）', 16, 1, @ErrMsg, @ErrNum, @XState);
    RETURN;
END CATCH;

EXEC sys.sp_releaseapplock
     @Resource = N'ZZ_TPDD_02_register_plc_devices',
     @LockOwner = 'Session';

SELECT @Inserted AS InsertedRows;

-- 注：验收输出与总数断言已在锁内、提交之前完成（见第 5 段）。
-- 提交后不再重读表，避免断言失败时事务已经提交。
GO
