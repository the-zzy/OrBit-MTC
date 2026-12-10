-- =====================================================================
-- 需求10 · 10：登记 2026-12-10 新增的 2 台怀兴（移远）设备（先台账、后槽位）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：两台接到 1 楼和 -1 楼，**先新增 TPDD 台账让数据进来**，
--   房间名与槽位（LocationNo）待定，先留空。
--     2CC68283EC9D → 1 楼
--     2CC68283E954 → -1 楼
--
-- 留空槽位的影响：
--   · dbo.APIBP_QuectelEnvPull 只按 Platform='quectel' + IsActivity=1 + IsCancel=0 取设备，
--     不看 LocationNo ⇒ **登记后下一轮编排就会拉数**（两台都是今天新建，数据都在 24 小时内，
--     不需要额外补历史）。
--   · 看板 dbo.WebAPI_THKanbanFlash 挂点要求 LocationNo BETWEEN 1 AND n，
--     留空即不上看板 —— 等房间名和槽位定了再补 UPDATE。
--   · -1 楼设计格 n=5 且已占满（pos 1~5），E954 之后要上看板需把 -1 楼扩到 6 格（另一次改动）。
--
-- 幂等：按 SN NOT EXISTS。
-- 取号：SysPKId 由 dbo.SysGetObjectPKId 取号，取号失败即中止。
-- 回滚：rollback/10-register-2-new-devices-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @Rc      INT      = 0;
DECLARE @SysPKId CHAR(12) = '';

-- ---------------------------------------------------------------------
-- 2CC68283EC9D → 1 楼（槽位待定）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283EC9D')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283EC9D），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283EC9D', N'HD-9W_EC9D', 1, N'HD-9W_EC9D', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_EC9D', NULL, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E954 → -1 楼（槽位待定）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E954')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E954），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E954', N'HD-9W_E954', -1, N'HD-9W_E954', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E954', NULL, N'HD-9W', @SysPKId);
END;

-- 核对：本次两台
SELECT RTRIM(SN) AS SN, DeviceName, Floor, LocationNo, Location, Platform, SupplierDeviceType, IsActivity, SysPKId
FROM   dbo.TemperatureDevice
WHERE  RTRIM(SN) IN ('2CC68283EC9D', '2CC68283E954');
