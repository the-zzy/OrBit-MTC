-- =====================================================================
-- 需求10 · 01：TPDD 温湿度台账登记 3 台怀兴（移远）新设备（纯数据）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 登记对象（平台 productKey = p11zM5「HD-9W兆驰」，与现有 [TH Monitor QuecProductKey] 一致，
-- 登记后 dbo.APIBP_QuectelEnvPull 无需改动即可拉到数）：
--   2CC68283E7CB → 负一楼 3 号槽（看板右侧第 1 格）
--   2CC68283E7D5 → 负一楼 4 号槽（看板右侧第 2 格）
--   2CC68283E684 → 负一楼 5 号槽（看板右侧第 3 格）
--
-- 槽位口径：看板 dbo.WebAPI_THKanbanFlash 二层以外楼层按 Floor + LocationNo 挂点，
--   负一层设计格 n = 5，bid = pos<=2 ? n-pos+1 : pos-2
--   ⇒ pos 3/4/5 → bid 1/2/3 → @Slot 坐标 x=789.5 / 838.6 / 887.7（右侧三格）。
--   负一层现有 pos 1（光学模组仓1）、pos 2（光学模组仓2），本批占 3/4/5，不重复。
--
-- 幂等：按 SN NOT EXISTS，重复执行不新增、不改动既有行。
-- 取号：SysPKId 由 dbo.SysGetObjectPKId 取号（与库内既有行同一规则），取号失败即中止。
-- 列按库内既有 quectel 两行写全（dbo.TemperatureDevice 共 13 列）。
-- SupplierDeviceType = 'HD-9W' 已在码表（父节点 URC1000003T0）内，本批不动码表。
--
-- 回滚：sql/01-register-3-quectel-devices-rollback.sql（按 3 个固定 SN + Platform='quectel' 精确删除）
-- =====================================================================
SET NOCOUNT ON;

DECLARE @Rc      INT      = 0;
DECLARE @SysPKId CHAR(12) = '';

-- ---------------------------------------------------------------------
-- 2CC68283E7CB → 负一楼 3 号槽
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E7CB')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E7CB），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E7CB', N'HD-9W_E7CB', -1, N'光学模组仓3', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E7CB', 3, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E7D5 → 负一楼 4 号槽
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E7D5')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E7D5），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E7D5', N'HD-9W_E7D5', -1, N'光学模组仓4', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E7D5', 4, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E684 → 负一楼 5 号槽
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E684')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E684），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E684', N'HD-9W_E684', -1, N'光学模组仓5', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E684', 5, N'HD-9W', @SysPKId);
END;
