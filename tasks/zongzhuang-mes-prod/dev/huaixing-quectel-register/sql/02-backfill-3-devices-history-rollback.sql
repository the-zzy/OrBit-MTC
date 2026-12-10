-- =====================================================================
-- 需求10 · 02 回滚：删除 3 台怀兴（移远）新设备补拉进来的数据
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：3 个固定 SN（= deviceKey）。这 3 台在本批之前 TemperatureDeviceData /
--   TemperatureDeviceDataWarn 里都是 0 行，删除后即回到登记前的数据状态。
--   台账行（dbo.TemperatureDevice）不动 —— 要删台账用 01-register-3-quectel-devices-rollback.sql。
--
-- ⚠️ 若之后这几台已由每 10 分钟的常态编排持续写入新数据，本脚本会把新数据一并删掉，
--   执行前先确认是否只想回到「本批之前」。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.TemperatureDeviceDataWarn
WHERE RTRIM(SN) IN ('2CC68283E7CB', '2CC68283E7D5', '2CC68283E684');

DELETE FROM dbo.TemperatureDeviceData
WHERE RTRIM(sn) IN ('2CC68283E7CB', '2CC68283E7D5', '2CC68283E684');
