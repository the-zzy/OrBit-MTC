-- =====================================================================
-- 需求10 · 01 回滚：删除本次登记的 3 台怀兴（移远）设备台账行
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：3 个固定 SN + Platform='quectel'（主键 SN 精确定位）。
-- 不删 dbo.TemperatureDeviceData / TemperatureDeviceDataWarn 里已写入的历史数据
-- （台账行删除后，这三台的历史明细仍在表里，按 SN 可查）。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.TemperatureDevice
WHERE RTRIM(SN) IN ('2CC68283E7CB', '2CC68283E7D5', '2CC68283E684')
  AND Platform = 'quectel';
