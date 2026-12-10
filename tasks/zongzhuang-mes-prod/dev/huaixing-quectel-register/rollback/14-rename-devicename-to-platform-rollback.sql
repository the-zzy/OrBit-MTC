-- =====================================================================
-- 需求10 · 14 回滚：DeviceName / DeviceShortName 改回「HD-9W_xxxx」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 仅回滚本次改名的 11 台；负一层 5 台（房间名）不在本次范围内，不动。
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'HD-9W_' + RIGHT(RTRIM(SN), 4),
       DeviceShortName = N'HD-9W_' + RIGHT(RTRIM(SN), 4),
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) IN ('2CC68283E5FD', '2CC68283E96F', '2CC68283E73F', '2CC68283E5F9',
                     '2CC68283E9FF', '2CC68283E65C', '2CC68283EC9F', '2CC68283E689',
                     '2CC68283E664', '2CC68283EC9D', '2CC68283E954')
  AND  DeviceName = N'HD-9W兆驰_' + RIGHT(RTRIM(SN), 4);
