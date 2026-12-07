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
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @ParentId   CHAR(12) = '';
DECLARE @Name       NVARCHAR(200) = N'PLCM 温湿度';
DECLARE @UserCodeId CHAR(12) = '';
DECLARE @Added      INT = 0;
-- 父节点必须是「供应商设备类型」那个码表根（2026-12-07 核查值 URC1000003T0）。
-- 参数值若被改过，脚本直接中止，不把型号写到别的父节点下。
DECLARE @ExpectedParentId CHAR(12) = 'URC1000003T0';

SELECT TOP 1 @ParentId = RTRIM(ISNULL(ParameterValue, ''))
FROM   dbo.SysParameter WITH (NOLOCK)
WHERE  ParameterName = N'[UCOD:Supplier Device Type]';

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

IF NOT EXISTS (SELECT 1 FROM dbo.UserCode WITH (NOLOCK)
               WHERE ParentUserCodeId = @ParentId AND RTRIM(UserCodeName) = @Name)
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'UserCode', @PKID = @UserCodeId OUTPUT;

    INSERT INTO dbo.UserCode
        (UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid, CreateUserId)
    VALUES
        (@UserCodeId, @Name, N'总装自有 PLCM 温湿度设备', 0, @ParentId, GETDATE(), '', '');

    SET @Added = @@ROWCOUNT;
END;

SELECT @Added AS AddedRows,
       @ParentId AS ParentUserCodeId,
       @UserCodeId AS NewUserCodeId,
       @Name AS UserCodeName;

-- 复核：下拉现在返回哪些
SELECT u.UserCodeName AS SupplierDeviceType
FROM   dbo.UserCode u WITH (NOLOCK)
WHERE  u.ParentUserCodeId = @ParentId
ORDER BY u.UserCodeName;
GO
