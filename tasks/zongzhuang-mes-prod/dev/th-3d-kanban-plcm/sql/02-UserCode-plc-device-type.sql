-- =====================================================================
-- 需求 2 · 第一步（配套）：供应商设备类型新增 'PLCM 温湿度'
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 背景：台账字段 SupplierDeviceType(MDF100000G5S) 的下拉来自
--       dbo.THSupplierDeviceType_ViewList，它是动态查 dbo.UserCode：
--         父节点 = SysParameter '[UCOD:Supplier Device Type]'（当前 URC1000003T0）
--       现有 4 项：TH4xW / HD-9W / WT308W / TH40W-EX。
--       台账那 5 台 PLCM 设备要填的型号 'PLCM 温湿度' 必须先在这里出现，
--       否则插件界面下拉里选不到（直接写库不受影响，但界面不可选）。
-- 影响：dbo.UserCode 新增 1 行（父 URC1000003T0 下）。
-- 幂等：按 父节点 + 名称 判断，重复执行不新增。
-- 回滚：DELETE FROM dbo.UserCode WHERE ParentUserCodeId=<父> AND UserCodeName=N'PLCM 温湿度';
-- =====================================================================
SET NOCOUNT ON;
-- 2026-12-08 七轮审查后改：去掉 READ UNCOMMITTED。
--   之前设了 READ UNCOMMITTED，即使去掉 NOLOCK 提示仍可能读到脏数据。
--   改成默认的 READ COMMITTED（已提交读），读到的一定是已提交的数据。
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @ParentId   NVARCHAR(100) = '';
DECLARE @Name       NVARCHAR(200) = N'PLCM 温湿度';
DECLARE @UserCodeId CHAR(12) = '';
DECLARE @Added      INT = 0;
-- 父节点必须是「供应商设备类型」那个码表根（2026-12-07 核查值 URC1000003T0）。
-- 参数值若被改过，脚本直接中止，不把型号写到别的父节点下。
-- 2026-12-08 二轮审查后改：@ParentId / @ExpectedParentId 用 NVARCHAR(100) 收，不再用 CHAR(12)。
--   原来 CHAR(12) 会把参数值截断成 12 位，正好可能截成期望父节点，造成「参数其实漂移了却比不出来」。
DECLARE @ExpectedParentId NVARCHAR(100) = N'URC1000003T0';
-- 2026-12-08 二轮审查后改：同名参数必须恰好 1 行。原来的 TOP 1 不识别重复，
--   参数表里出现两行同名字符串时会随机取一行，父节点判定不可靠。
DECLARE @ParamCnt INT = 0;

-- 2026-12-08 三轮审查后改（阻断项）：原来分两次 NOLOCK 读 SysParameter
--   （一次 COUNT、一次取值），两次读可能落在不同的数据状态上，计数与取值对不上。
--   改成一次读进表变量，计数与取值来自同一份快照。
--   并发幂等：dbo.UserCode 没有 (父节点, 名称) 唯一约束，光靠「先查再插」在并发下会插重复行。
--   这里用 sp_getapplock 取会话级应用锁把「查 + 插」串行化，锁释放后重复执行也不会重复插入。
DECLARE @Param TABLE (
    Cnt INT NOT NULL,
    Val NVARCHAR(100) NOT NULL
);

-- 2026-12-08 六轮审查后改（阻断项）：原来用 NOLOCK 读 SysParameter，可能读到脏数据
--   （读到未提交/已回滚的行），导致计数或取值不是真实状态。
--   改成不加 NOLOCK 的普通读（走共享锁，读到的是已提交的数据）；
--   脚本其余地方读台账仍用 UPDLOCK/HOLDLOCK（写入保护范围内）。
INSERT INTO @Param (Cnt, Val)
SELECT COUNT(*), ISNULL(MAX(RTRIM(ISNULL(ParameterValue, ''))), N'')
FROM   dbo.SysParameter
WHERE  ParameterName = N'[UCOD:Supplier Device Type]';

SELECT @ParamCnt = Cnt, @ParentId = Val FROM @Param;

IF @ParamCnt <> 1
BEGIN
    RAISERROR(N'SysParameter [UCOD:Supplier Device Type] 应恰好 1 行，实际 %d 行，脚本中止（父节点无法唯一确定）', 16, 1, @ParamCnt);
    SET NOCOUNT OFF;
    RETURN;
END;

IF ISNULL(@ParentId, '') = ''
BEGIN
    RAISERROR(N'SysParameter 缺少 [UCOD:Supplier Device Type]，无法定位供应商设备类型父节点', 16, 1);
    SET NOCOUNT OFF;
    RETURN;
END;

IF @ParentId <> @ExpectedParentId
BEGIN
    RAISERROR(N'SysParameter [UCOD:Supplier Device Type] 当前为 %s，与核查值 %s 不一致，脚本中止（防止型号写到别的父节点下）', 16, 1, @ParentId, @ExpectedParentId);
    SET NOCOUNT OFF;
    RETURN;
END;

-- 应用锁：把「查 + 插」串行化，避免并发下插出重复行（UserCode 无唯一约束兜底）。
-- 锁名固定；LockOwner='Session'，用完显式释放；会话结束也会自动释放。
-- 2026-12-08 四轮审查后改（阻断项）：
--   异常路径必须释放锁 —— 原写法在插入报错时直接跳过 sp_releaseapplock，锁一直挂在会话上。
--   现在把「查 + 插」放进 TRY/CATCH，CATCH 里先释放锁再抛。
--   取号必须检查返回码与输出：取号失败不写空键，直接中止。
DECLARE @LockResult INT;
DECLARE @Rc        INT;
DECLARE @ErrNum    INT;
DECLARE @ErrMsg    NVARCHAR(400);

EXEC @LockResult = sys.sp_getapplock
     @Resource = N'ZZ_TPDD_02_UserCode_plc_device_type',
     @LockMode = 'Exclusive',
     @LockOwner = 'Session',
     @LockTimeout = 10000;

IF @LockResult < 0
BEGIN
    RAISERROR(N'取应用锁失败（sp_getapplock 返回 %d），脚本中止（无法保证并发下不重复插入）', 16, 1, @LockResult);
    SET NOCOUNT OFF;
    RETURN;
END;

BEGIN TRY

    IF NOT EXISTS (SELECT 1 FROM dbo.UserCode WITH (UPDLOCK, HOLDLOCK)
                   WHERE ParentUserCodeId = @ParentId AND RTRIM(UserCodeName) = @Name)
    BEGIN
        SET @UserCodeId = '';
        SET @Rc = 0;
        EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'UserCode', @PKID = @UserCodeId OUTPUT;

        IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@UserCodeId, ''))) = ''
        BEGIN
            RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，UserCodeId=%s，脚本中止（不写入空键）', 16, 1, @Rc, @UserCodeId);
        END;

        INSERT INTO dbo.UserCode
            (UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid, CreateUserId)
        VALUES
            (@UserCodeId, @Name, N'总装自有 PLCM 温湿度设备', 0, @ParentId, GETDATE(), '', '');

        SET @Added = @@ROWCOUNT;
    END;

    -- 校验（在锁内、释放锁之前）：
    --   ① 父节点下必须恰好一项同名（总数 5 可能掩盖同名重复 —— UserCodeId 是主键，
    --      挡不住「不同主键的同名项」，所以要单独查同名项的数量）；
    --   ② 父节点下总数必须为 5（既有 4 项 + 本次 1 项）。
    -- 校验不通过 → 抛错 → 走 CATCH（释放锁）→ 中止，不报成功。
    DECLARE @SameNameCount INT = 0;
    DECLARE @TypeCount      INT = 0;

    SELECT @SameNameCount = COUNT(*)
    FROM   dbo.UserCode WITH (UPDLOCK, HOLDLOCK)
    WHERE  ParentUserCodeId = @ParentId AND RTRIM(UserCodeName) = @Name;

    SELECT @TypeCount = COUNT(*)
    FROM   dbo.UserCode WITH (UPDLOCK, HOLDLOCK)
    WHERE  ParentUserCodeId = @ParentId;

    IF @SameNameCount <> 1 OR @TypeCount <> 5
    BEGIN
        RAISERROR(N'型号新增校验失败：父节点 %s 下同名项 %d 项（应为 1）、型号总数 %d 项（应为 5），脚本中止', 16, 1, @ParentId, @SameNameCount, @TypeCount);
    END;

END TRY
BEGIN CATCH
    SET @ErrNum = ERROR_NUMBER();
    SET @ErrMsg = ERROR_MESSAGE();

    EXEC sys.sp_releaseapplock
         @Resource = N'ZZ_TPDD_02_UserCode_plc_device_type',
         @LockOwner = 'Session';

    RAISERROR(N'型号新增中止：%s（ErrNumber=%d）', 16, 1, @ErrMsg, @ErrNum);
    SET NOCOUNT OFF;
    RETURN;
END CATCH;

EXEC sys.sp_releaseapplock
     @Resource = N'ZZ_TPDD_02_UserCode_plc_device_type',
     @LockOwner = 'Session';

SELECT @Added AS AddedRows,
       @ParentId AS ParentUserCodeId,
       @UserCodeId AS NewUserCodeId,
       @Name AS UserCodeName,
       N'ServerMessage:操作成功' AS ReturnMessage;

-- 复核：下拉现在返回哪些
-- 注：总数与同名项的断言已在锁内、释放锁之前完成（见上文校验段）。
SELECT u.UserCodeName AS SupplierDeviceType
FROM   dbo.UserCode u WITH (NOLOCK)
WHERE  u.ParentUserCodeId = @ParentId
ORDER BY u.UserCodeName;
GO
