-- =====================================================================
-- 需求10 · 14：DeviceName / DeviceShortName 改成平台原名「HD-9W兆驰_xxxx」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：设备名称与移远平台上的原名（deviceName）保持一致。
--   平台原名格式：HD-9W兆驰_ + deviceKey 后四位（平台 sn 字段为空，MES 的 SN 只能用 deviceKey）。
--
-- 影响 11 行（只改 DeviceName / DeviceShortName / ModifyDate）：
--   第二批 9 台（3/4/5/7 楼）+ 本次新增 2 台（1 楼 / -1 楼）
--   负一层 5 台（光学模组仓1/2、光学模切车间、光学原材仓、光学印刷车间）
--   是用户此前在页面上改成房间名的，**本次不动**。
--
-- 幂等：仅在 DeviceName 仍是旧值「HD-9W_xxxx」时更新，重复执行结果一致。
-- 不动 SN / Floor / LocationNo / Location / Platform / 型号。
--
-- 回滚：rollback/14-rename-devicename-to-platform-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'HD-9W兆驰_' + RIGHT(RTRIM(SN), 4),
       DeviceShortName = N'HD-9W兆驰_' + RIGHT(RTRIM(SN), 4),
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) IN ('2CC68283E5FD', '2CC68283E96F', '2CC68283E73F', '2CC68283E5F9',
                     '2CC68283E9FF', '2CC68283E65C', '2CC68283EC9F', '2CC68283E689',
                     '2CC68283E664', '2CC68283EC9D', '2CC68283E954')
  AND  DeviceName = N'HD-9W_' + RIGHT(RTRIM(SN), 4);

-- 核对：全部 quectel 设备
SELECT Floor, LocationNo, RTRIM(SN) AS SN, DeviceName, DeviceShortName, Location
FROM   dbo.TemperatureDevice
WHERE  Platform = 'quectel' AND IsCancel = 0
ORDER  BY Floor, LocationNo;
