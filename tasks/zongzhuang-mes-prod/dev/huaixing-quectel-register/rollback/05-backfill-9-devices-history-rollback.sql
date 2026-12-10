-- =====================================================================
-- 需求10 · 05 回滚：删除第二批 9 台怀兴（移远）新设备的数据
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：9 个固定 SN（= deviceKey）。
-- ⚠️ 这 9 台 2026-12-10 15:42 才登记，15:50 起由每 10 分钟的常态编排持续写入，
--    本脚本会把补拉 + 常态拉取写入的行一并删掉（不只是补拉那部分）。
--    若只想回到「登记前」，本脚本即可；若只想删补拉的部分，无法区分，不提供。
-- 台账行（dbo.TemperatureDevice）不动 —— 要删台账用 03-register-9-quectel-devices-rollback.sql。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.TemperatureDeviceDataWarn
WHERE RTRIM(SN) IN ('2CC68283E5FD', '2CC68283E96F', '2CC68283E73F', '2CC68283E5F9',
                    '2CC68283E9FF', '2CC68283E65C', '2CC68283EC9F', '2CC68283E689',
                    '2CC68283E664');

DELETE FROM dbo.TemperatureDeviceData
WHERE RTRIM(sn) IN ('2CC68283E5FD', '2CC68283E96F', '2CC68283E73F', '2CC68283E5F9',
                    '2CC68283E9FF', '2CC68283E65C', '2CC68283EC9F', '2CC68283E689',
                    '2CC68283E664');
