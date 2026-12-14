-- =====================================================================
-- 回滚：删除 5CBA754DFBF0 的台账登记行
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：固定 SN + Platform='quectel'（主键 SN 精确定位）。
-- 不删 dbo.TemperatureDeviceData / TemperatureDeviceDataWarn 里已写入的历史数据
-- （台账行删除后，历史明细仍在表里，按 SN 可查）。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.TemperatureDevice
WHERE RTRIM(SN) = '5CBA754DFBF0'
  AND Platform = 'quectel';
