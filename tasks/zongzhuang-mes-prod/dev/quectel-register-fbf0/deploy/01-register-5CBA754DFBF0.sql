-- =====================================================================
-- 总装移远温湿度：登记 2026-12-14 新增设备 5CBA754DFBF0（纯数据）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 位置口径（用户 2026-12-14 截图箭头指向「一层左翼唯一那一格」，当前为空位）：
--   Floor = 1；看板 WebAPI_THKanbanFlash（现网 2026-12-14 09:41 版）一层设计格 n = 3、左翼格数 lc = 1，
--   挂点 bid = n - pos + 1 ⇒ LocationNo 1 = 左翼（bid 3，@Slot (1,3,321.4,492.8)），
--   LocationNo 2/3 = 右翼（bid 1/2，x = 814.0 / 863.1）。
--   一层现占 LocationNo 2（2CC68283EC9D TV成品滑道线），1 号空闲，不冲突。
--
-- 房间名：用户 2026-12-14 确认 = N'实验室'。
--
-- 取数口径：设备挂在 p11wi3（HD-9W）产品节点；现网已支持多 productKey
--   （[TH Monitor QuecProductKeys] = p11zM5,p11wi3，2026-12-14 16:50 发布），
--   登记后下一轮编排即可进数，不需要改过程。
--
-- 幂等：按 SN NOT EXISTS，重复执行不新增、不改动既有行。
-- 取号：SysPKId 由 dbo.SysGetObjectPKId 取号（与库内既有行同一规则），取号失败即中止。
-- 列按库内既有 quectel 行写全（dbo.TemperatureDevice 共 13 列）。
-- 回滚：rollback/01-register-5CBA754DFBF0.rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @Rc      INT      = 0;
DECLARE @SysPKId CHAR(12) = '';

IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '5CBA754DFBF0')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=5CBA754DFBF0），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('5CBA754DFBF0', N'HD-9W_FBF0', 1, N'实验室', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_FBF0', 1, N'HD-9W', @SysPKId);
END;
