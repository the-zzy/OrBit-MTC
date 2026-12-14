-- =====================================================================
-- 总装移远温湿度：登记 2026-12-14 新增设备 5CBA754DFCB6（纯数据）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 位置口径（用户 2026-12-14 截图标注「1号楼3楼A4仓库」，红框在三层左翼最靠电梯的一格）：
--   Floor = 3；看板 WebAPI_THKanbanFlash 三层设计格 n = 6，
--   pos 1/2/3 = 左翼（bid 6/5/4，@Slot x = 272.4 / 321.5 / 370.6），pos 4/5/6 = 右翼（bid 1/2/3）。
--   ⇒ 红框那格 = LocationNo 3。
--   三层现占 pos 1（尘埃粒子1）、5（A1 仓库）、6（A2 上料组），pos 3 空闲，不冲突。
--   房间名按用户标注原样写入 Location；DeviceName 用平台设备名（与既有行一致）。
--
-- ⚠️ 发布顺序：本文件必须在 APIBP_QuectelEnvPull.multiproductkey.sql + sysparam.sql 之后执行。
--   这台设备挂在 p11wi3 产品节点；旧过程钉死 p11zM5，取不到数会整批 RETURN -1，
--   连累现有 16 台设备一起断更。
--
-- 幂等：按 SN NOT EXISTS，重复执行不新增、不改动既有行。
-- 取号：SysPKId 由 dbo.SysGetObjectPKId 取号（与库内既有行同一规则），取号失败即中止。
-- 列按库内既有 quectel 行写全（dbo.TemperatureDevice 共 13 列）。
-- SupplierDeviceType = 'HD-9W' 已在码表内，本批不动码表。
-- 回滚：rollback/02-register-5CBA754DFCB6.rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @Rc      INT      = 0;
DECLARE @SysPKId CHAR(12) = '';

IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '5CBA754DFCB6')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=5CBA754DFCB6），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('5CBA754DFCB6', N'HD-9W_FCB6', 3, N'1号楼3楼A4仓库', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_FCB6', 3, N'HD-9W', @SysPKId);
END;
