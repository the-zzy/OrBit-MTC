-- =====================================================================
-- 需求 2 · 第一步：TPDD 温湿度插件台账新增 5 台总装 PLCM 设备
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 本文件 = 三步纯数据/下拉变更。没有新增存储过程、没有显式事务、没有应用锁、没有游标：
--   1) 台账「数据来源平台」下拉增加 'PLC'（改 dbo.THPlatform_ViewList）
--   2) 供应商设备类型增加 'PLCM 温湿度'（dbo.UserCode +1 行）
--   3) 台账新增 5 台 PLCM 设备（dbo.TemperatureDevice +5 行，6 → 11 行）
--
-- 为什么第 1、2 步必须一起做：
--   - Platform 字段是必填下拉（ValueList='THPlatform_ViewList'）。
--     若下拉里没有 'PLC'，插件界面打开这行时 Platform 显示空，
--     用户随手一存就会把 Platform 写回默认的 '1weilian'，本批数据被改掉。
--   - SupplierDeviceType 由 dbo.TemperatureDeviceSaveData 校验：
--     值必须在 dbo.UserCode 的 '[UCOD:Supplier Device Type]' 父节点下，
--     否则插件界面里编辑这 5 台会被拒绝（报「供应商设备类型不在值列表内」）。
--
-- 幂等：重复执行不产生重复行、不改变已有 6 行。
--   - 第 2 步按（父节点 + 名称）NOT EXISTS；
--   - 第 3 步按 SN NOT EXISTS（SN 是唯一聚簇主键）。
--   - 同 SN 已存在但 Platform/Floor/LocationNo 不同 → 报错中止，不覆盖既有行。
--
-- 不开事务的理由：本批是纯数据新增，每行独立且幂等，
--   中途失败重跑即可收敛，不存在需要整体回滚的跨行一致性依赖。
--   （存储过程强制规则第 1 条同样要求过程内不管理事务。）
--
-- 楼层推导（dbo.Workcenter.WorkcenterDescription）：
--   Z301「TV总装 三楼1线」→ 3 楼；Z411「TV总装 四楼11线」→ 4 楼；
--   Z408「TV总线 四楼8线」→ 4 楼；Z508「TV总装 五楼8线」→ 5 楼；
--   Z507「TV总装 五楼7线」→ 5 楼。
-- ⚠ LocationNo = 楼宇图槽位，现场确认后改 @DevMap 即可。
--   既有 3/4/5 楼各只有 1 行仓库设备且 LocationNo=3，本批占 1/2 号槽，不重复。
--
-- 回滚：sql/02-tpdd-insert-plc-devices-rollback.sql
-- =====================================================================
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

-- =====================================================================
-- 校验段（只读）：全部检查放在任何写入之前。
-- 2026-12-08 九轮审查后改（阻断项）：原来冲突检查排在「下拉改写」与「码表写入」之后，
--   一旦中止，执行器没有外层事务时前面两处变更已经落库，留下部分变更。
--   现在所有校验集中在这一段，全部通过后才开始写入；任一项不通过直接中止，不写任何东西。
-- =====================================================================
DECLARE @ParentId   CHAR(12) = 'URC1000003T0';
DECLARE @TypeName   NVARCHAR(200) = N'PLCM 温湿度';
DECLARE @UserCodeId CHAR(12) = '';
DECLARE @Rc         INT = 0;
DECLARE @Conflict   NVARCHAR(2000) = N'';
DECLARE @CurSN      CHAR(12) = '';
DECLARE @CurSysPKId CHAR(12) = '';
DECLARE @Seq        INT = 1;
DECLARE @MaxSeq     INT = 0;

-- 本次实际写入的键（台账用 INSERT ... OUTPUT 捕获）—— 仅用于末尾展示，
-- 不承担回滚职责：回滚按「这 5 个 SN + Platform='PLC'」删即可
-- （这 5 个 SN 发布前在台账里不存在，库内出现且 Platform='PLC' 的就是本批插的）。
DECLARE @InsertedKeys TABLE (
    SN      CHAR(12) NOT NULL PRIMARY KEY,
    SysPKId CHAR(12) NOT NULL
);
DECLARE @UserCodeInserted BIT = 0;

-- 五台设备的映射（校验段与写入段共用）
DECLARE @DevMap TABLE (
    seq                INT            NOT NULL PRIMARY KEY,
    SN                 CHAR(12)       NOT NULL UNIQUE,
    Floor              INT            NOT NULL,
    Location           NVARCHAR(400)  NOT NULL,
    LocationNo         INT            NOT NULL,
    DeviceName         NVARCHAR(400)  NOT NULL,
    SupplierDeviceType NVARCHAR(200)  NOT NULL
);

INSERT INTO @DevMap (seq, SN, Floor, Location, LocationNo, DeviceName, SupplierDeviceType)
VALUES
    (1, '3007667',  3, N'TV总装 三楼1线 Z301',  1, N'三1线 温湿度 PLCM', N'PLCM 温湿度'),
    (2, 'SZ4F1M',   4, N'TV总装 四楼11线 Z411', 1, N'四11线 温湿度 PLCM', N'PLCM 温湿度'),
    (3, 'SZ4F8-1M', 4, N'TV总线 四楼8线 Z408',  2, N'四8线 温湿度 PLCM',  N'PLCM 温湿度'),
    (4, 'SZ5F1M',   5, N'TV总装 五楼8线 Z508',  1, N'五8线 温湿度 PLCM', N'PLCM 温湿度'),
    (5, 'SZ5F7M',   5, N'TV总装 五楼7线 Z507',  2, N'五7线 温湿度 PLCM', N'PLCM 温湿度');

-- 校验 1：父节点参数必须恰好一条，且值等于核查值 URC1000003T0。
--   原来硬编码父节点，不核对 SysParameter —— 参数被改过时会把型号写到别的父节点下。
DECLARE @ParamCnt INT = 0;
DECLARE @ParamVal NVARCHAR(100) = N'';

SELECT @ParamCnt = COUNT(*),
       @ParamVal  = ISNULL(MAX(RTRIM(ISNULL(ParameterValue, ''))), N'')
FROM   dbo.SysParameter
WHERE  ParameterName = N'[UCOD:Supplier Device Type]';

IF @ParamCnt <> 1 OR @ParamVal <> N'URC1000003T0'
BEGIN
    RAISERROR(N'校验中止：SysParameter [UCOD:Supplier Device Type] 应恰好 1 行且值为 URC1000003T0，实际 %d 行、值 %s', 16, 1, @ParamCnt, @ParamVal);
    RETURN;
END;

-- 校验 2：码表里「父节点 + 名称」已存在的项必须恰好 0 条或 1 条。
--   0 条 = 本次新增；1 条 = 上次已插入（重跑），正常。
--   ≥2 条说明有同名重复项（不同 UserCodeId 的同名行），本批不能在这种状态下继续。
DECLARE @SameNameCount INT = 0;

SELECT @SameNameCount = COUNT(*)
FROM   dbo.UserCode
WHERE  ParentUserCodeId = @ParentId AND RTRIM(UserCodeName) = @TypeName;

IF @SameNameCount > 1
BEGIN
    RAISERROR(N'校验中止：父节点 %s 下已有 %d 项同名型号 %s，存在重复项，请人工清理后再执行', 16, 1, @ParentId, @SameNameCount, @TypeName);
    RETURN;
END;

-- 校验 3：同 SN 已存在的台账行，配置必须与本次一致（Platform / 楼层 / 槽位 / 名称 /
--   短名 / 型号 / 启用状态 / 取消状态全部比对）。
--   原来只比 Platform、楼层、槽位三项，型号或名称不同、或该行已被停用/取消时会被静默跳过。
--   NULL 一律判为不一致（表结构不允许 NULL，但脚本不假设）。
SELECT @Conflict = @Conflict
     + N'SN=' + ISNULL(RTRIM(t.SN), N'?')
     + N' 已存在但配置不同(现有 Platform=' + ISNULL(t.Platform, N'(NULL)')
     + N', Floor=' + ISNULL(CAST(t.Floor AS NVARCHAR(10)), N'(NULL)')
     + N', LocationNo=' + ISNULL(CAST(t.LocationNo AS NVARCHAR(10)), N'(NULL)')
     + N', Location=' + ISNULL(t.Location, N'(NULL)')
     + N', DeviceName=' + ISNULL(t.DeviceName, N'(NULL)')
     + N', DeviceShortName=' + ISNULL(t.DeviceShortName, N'(NULL)')
     + N', SupplierDeviceType=' + ISNULL(t.SupplierDeviceType, N'(NULL)')
     + N', IsActivity=' + ISNULL(CAST(t.IsActivity AS NVARCHAR(1)), N'(NULL)')
     + N', IsCancel=' + ISNULL(CAST(t.IsCancel AS NVARCHAR(1)), N'(NULL)') + N')；'
FROM   dbo.TemperatureDevice t
INNER JOIN @DevMap d ON RTRIM(d.SN) = RTRIM(t.SN)
WHERE  t.Platform IS NULL OR t.Platform <> N'PLC'
   OR  t.Floor IS NULL OR t.Floor <> d.Floor
   OR  t.LocationNo IS NULL OR t.LocationNo <> d.LocationNo
   OR  ISNULL(t.Location, N'') <> d.Location
   OR  ISNULL(t.DeviceName, N'') <> d.DeviceName
   OR  ISNULL(t.DeviceShortName, N'') <> d.DeviceName
   OR  ISNULL(t.SupplierDeviceType, N'') <> d.SupplierDeviceType
   OR  t.IsActivity IS NULL OR t.IsActivity <> 1
   OR  t.IsCancel IS NULL OR t.IsCancel <> 0;

IF @Conflict <> N''
BEGIN
    RAISERROR(N'校验中止：%s 请先人工核对后再执行（脚本不覆盖既有行）', 16, 1, @Conflict);
    RETURN;
END;

-- 校验 4：目标槽位不能已被别的启用设备占用（楼层 + 槽位成对比较）。
--   同一台设备（同 SN）不算占用；SN 为空的占位行算占用。
SELECT @Conflict = @Conflict
     + N'；' + ISNULL(CAST(t.Floor AS NVARCHAR(10)), N'?') + N' 楼 '
     + ISNULL(CAST(t.LocationNo AS NVARCHAR(10)), N'?') + N' 号已被 '
     + ISNULL(RTRIM(t.SN), N'(SN 为空的占位行)') + N' 占用'
FROM   dbo.TemperatureDevice t
INNER JOIN @DevMap d ON d.Floor = t.Floor AND d.LocationNo = t.LocationNo
WHERE  t.IsActivity = 1 AND t.IsCancel = 0
  AND  CASE WHEN t.SN IS NULL THEN 1
            WHEN RTRIM(t.SN) = RTRIM(d.SN) THEN 0
            ELSE 1 END = 1;

IF @Conflict <> N''
BEGIN
    RAISERROR(N'校验中止：%s 同层槽位必须互不重复', 16, 1, @Conflict);
    RETURN;
END;

-- 校验段全部通过。下面才开始写入。

-- ---------------------------------------------------------------------
-- 1) 平台下拉加 'PLC'
--    用动态 EXEC(ALTER) 是因为 ALTER PROCEDURE 必须是批内第一条语句，
--    放前面的 SET 会让它单独成批。
--    保留旧定义的 @QueryParameter、Platform 结果列与 0/-1 返回约定；
--    按存储过程强制规则第 3 条补 @I_ReturnMessage 输出（置于参数列表末尾、
--    带默认值，既有调用方只传 @QueryParameter 或不传参，调用方式不变）。
-- ---------------------------------------------------------------------
EXEC (N'
ALTER PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter  NVARCHAR(100) = N'''',
    @I_ReturnMessage NVARCHAR(MAX)  = N'''' OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        SET @I_ReturnMessage = N'''';

        SELECT v.Platform
        FROM (VALUES (N''1weilian'')
                   , (N''quectel'')
                   , (N''PLC'')) v(Platform);

        SET @I_ReturnMessage = N''ServerMessage:操作成功'';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg  NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N''THPlatform_ViewList'', N''SQL_EXCEPTION'', N''CATCH'', N''数据来源平台值列表异常'',
                @ErrNum, @ErrLine, @ErrMsg, NULL);

        SET @I_ReturnMessage = N''ServerMessage:'' + @ErrMsg;
        RETURN -1;
    END CATCH
END
');

-- ---------------------------------------------------------------------
-- 2) 码表：供应商设备类型新增 'PLCM 温湿度'
--    父节点与同名项数量已在校验段核对过（此处只做写入）。
--    UserCodeId 用 dbo.SysGetObjectPKId 取号（表头 URC1，与既有 4 项同规则）；
--    取号失败不写空键。
-- ---------------------------------------------------------------------
IF @SameNameCount = 0
BEGIN
    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'UserCode', @PKID = @UserCodeId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@UserCodeId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，UserCodeId=%s，脚本中止（不写入空键）', 16, 1, @Rc, @UserCodeId);
        RETURN;
    END;

    INSERT INTO dbo.UserCode
        (UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid, CreateUserId)
    VALUES
        (@UserCodeId, @TypeName, N'总装自有 PLCM 温湿度设备', 0, @ParentId, GETDATE(), '', '');

    SET @UserCodeInserted = 1;
END;


-- ---------------------------------------------------------------------
-- 3) 台账：新增 5 台 PLCM 设备
--    冲突与槽位占用已在校验段核对过（此处只做写入）。
--    SysPKId 用 dbo.SysGetObjectPKId 取号（表头 TEMP，与既有 6 行同规则）；
--    插件树/主视图按 SN 或 SysPKId 两种键都能命中。
--
--    2026-12-08 十一轮修订：原先为兜「中途失败丢回滚键」建的持久表
--    dbo.TemperatureDeviceInsertLog 已删除（那个场景不成立，见证据包 F 节）。
--    回滚键就是「库内 Platform='PLC' 的这 5 个 SN」——
--    这 5 个 SN 发布前在台账里不存在，库内出现且 Platform='PLC' 的就是本批插的。
-- ---------------------------------------------------------------------
SELECT @MaxSeq = ISNULL(MAX(seq), 0) FROM @DevMap;

WHILE @Seq <= @MaxSeq
BEGIN
    SET @CurSN = '';
    SET @CurSysPKId = '';

    SELECT @CurSN = RTRIM(d.SN)
    FROM   @DevMap d
    WHERE  d.seq = @Seq;

    IF @CurSN <> ''
       AND NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice t WHERE RTRIM(t.SN) = @CurSN)
    BEGIN
        SET @Rc = 0;
        EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @CurSysPKId OUTPUT;

        IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@CurSysPKId, ''))) = ''
        BEGIN
            RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，SysPKId=%s（SN=%s），脚本中止（不写入空键）。已落库的行按 SN + Platform=''PLC'' 回滚即可', 16, 1, @Rc, @CurSysPKId, @CurSN);
            RETURN;
        END;

        INSERT INTO dbo.TemperatureDevice
            (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
             IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
        OUTPUT INSERTED.SN, INSERTED.SysPKId INTO @InsertedKeys (SN, SysPKId)
        SELECT RTRIM(d.SN), d.DeviceName, d.Floor, d.Location, 'PLC', 1, GETDATE(), GETDATE(),
               0, d.DeviceName, d.LocationNo, d.SupplierDeviceType, @CurSysPKId
        FROM   @DevMap d
        WHERE  d.seq = @Seq;
    END;

    SET @Seq = @Seq + 1;
END;

-- ---------------------------------------------------------------------
-- 4) 断言与核对
-- 2026-12-08 九轮审查后改（阻断项）：原来只展示计数、不断言，也不实调下拉验证。
-- ---------------------------------------------------------------------

-- 4a) 实调平台下拉，验证返回码、消息与三个返回值
--     2026-12-08 十轮审查后改（阻断项）：原来把 (SELECT COUNT(*) FROM @Platforms)
--     直接作为 RAISERROR 的格式化实参 —— SQL Server 2016 不接受子查询作格式化实参，
--     整个批次编译不过。现在先赋值给局部变量再传。
--     同时失败即中止，不再往下输出验收结果。
DECLARE @Rc2    INT = 0;
DECLARE @Msg    NVARCHAR(MAX) = N'';
DECLARE @Cnt    INT = 0;
DECLARE @Platforms TABLE (Platform NVARCHAR(100) NOT NULL);

EXEC @Rc2 = dbo.THPlatform_ViewList @QueryParameter = N'', @I_ReturnMessage = @Msg OUTPUT;

INSERT INTO @Platforms (Platform)
EXEC dbo.THPlatform_ViewList @QueryParameter = N'';

SELECT @Cnt = COUNT(*) FROM @Platforms;

IF @Rc2 <> 0 OR @Msg <> N'ServerMessage:操作成功'
   OR @Cnt <> 3
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'1weilian')
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'quectel')
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'PLC')
BEGIN
    SELECT @Rc2 AS ViewListReturnCode, @Msg AS ViewListMessage;
    RAISERROR(N'断言失败：平台下拉返回码=%d，消息=%s，返回值条数=%d（应为 3：1weilian/quectel/PLC）', 16, 1, @Rc2, @Msg, @Cnt);
    RETURN;
END;

SELECT @Rc2 AS ViewListReturnCode, @Msg AS ViewListMessage;
SELECT Platform FROM @Platforms ORDER BY Platform;

-- 4b) 计数断言：Platform='PLC' = 5 行；全表 = 11 行（原 6 行 + 新增 5 行）；码表父节点下 = 5 项
DECLARE @PlcTotal   INT = 0;
DECLARE @AllTotal   INT = 0;
DECLARE @TypeTotal  INT = 0;

SELECT @PlcTotal = COUNT(*) FROM dbo.TemperatureDevice
WHERE  ISNULL(Platform, N'1weilian') = N'PLC';

SELECT @AllTotal = COUNT(*) FROM dbo.TemperatureDevice;

SELECT @TypeTotal = COUNT(*) FROM dbo.UserCode
WHERE  ParentUserCodeId = @ParentId;

IF @PlcTotal <> 5 OR @AllTotal <> 11 OR @TypeTotal <> 5
BEGIN
    SELECT @PlcTotal AS PlcDeviceRows, @AllTotal AS AllDeviceRows, @TypeTotal AS DeviceTypeRows;
    RAISERROR(N'断言失败：Platform=PLC 行数=%d（应为 5），全表行数=%d（应为 11），码表父节点下项数=%d（应为 5）', 16, 1, @PlcTotal, @AllTotal, @TypeTotal);
    RETURN;
END;

SELECT @PlcTotal  AS PlcDeviceRows,
       @AllTotal  AS AllDeviceRows,
       @TypeTotal AS DeviceTypeRows;

-- 4c) 本次实际写入的键：台账 SN + SysPKId（INSERT ... OUTPUT 捕获）、码表 UserCodeId。
--     回滚脚本按这 5 个 SN + Platform='PLC' 恢复即可 ——
--     这 5 个 SN 发布前在台账里不存在（发布前只读核对：台账 6 行、Platform 无 PLC），
--     库内出现且 Platform='PLC' 的行就是本批插的，不存在误删既有行的可能。
SELECT k.SN, k.SysPKId, t.DeviceName, t.Floor, t.Location, t.LocationNo, t.Platform,
       t.IsActivity, t.IsCancel, t.SupplierDeviceType, t.CreateDate, t.ModifyDate,
       N'本次插入' AS BatchFlag
FROM   @InsertedKeys k
INNER JOIN dbo.TemperatureDevice t
        ON  RTRIM(t.SN) = RTRIM(k.SN)
        AND RTRIM(t.SysPKId) = RTRIM(k.SysPKId)
ORDER BY t.Floor, t.LocationNo, t.SN;

SELECT @UserCodeId AS NewUserCodeId, @UserCodeInserted AS UserCodeInsertedThisRun;

-- 4d) 本批五台设备的最终台账行（本次插入 + 发布前已存在被幂等跳过的，一并列出对照）
SELECT t.SN, t.SysPKId, t.DeviceName, t.Floor, t.Location, t.LocationNo, t.Platform,
       t.IsActivity, t.IsCancel, t.SupplierDeviceType, t.CreateDate, t.ModifyDate,
       CASE WHEN EXISTS (SELECT 1 FROM @InsertedKeys k
                         WHERE  RTRIM(k.SN) = RTRIM(t.SN)
                            AND  RTRIM(k.SysPKId) = RTRIM(t.SysPKId))
            THEN N'本次插入'
            ELSE N'发布前已存在（本次未插入）' END AS BatchFlag
FROM   dbo.TemperatureDevice t
WHERE  RTRIM(t.SN) IN (SELECT RTRIM(d.SN) FROM @DevMap d)
ORDER BY t.Floor, t.LocationNo, t.SN;
GO
