-- =====================================================================
-- 需求10 · 10 回滚：删除本次登记的 2 台设备台账行
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：2 个固定 SN + Platform='quectel'。
-- 不删 TemperatureDeviceData / TemperatureDeviceDataWarn 里已写入的数据
-- （要一起删见 02/05 回滚脚本的写法）。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.TemperatureDevice
WHERE RTRIM(SN) IN ('2CC68283EC9D', '2CC68283E954')
  AND Platform = 'quectel';
