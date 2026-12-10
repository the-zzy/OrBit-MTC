-- =====================================================================
-- 需求10 · 13 回滚：删除这两台设备的数据
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：2 个固定 SN。
-- ⚠️ 会把常态编排写入的行一并删掉（无法只删补拉的部分）。
-- 台账行不动 —— 要删台账用 10-register-2-new-devices-rollback.sql。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.TemperatureDeviceDataWarn
WHERE RTRIM(SN) IN ('2CC68283EC9D', '2CC68283E954');

DELETE FROM dbo.TemperatureDeviceData
WHERE RTRIM(sn) IN ('2CC68283EC9D', '2CC68283E954');
