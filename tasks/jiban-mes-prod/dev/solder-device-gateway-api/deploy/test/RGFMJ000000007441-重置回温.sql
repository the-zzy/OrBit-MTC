-- ============================================================
-- RGFMJ000000007441 重置回温（2026-12-11 收工）
-- 目的：清掉这台设备反复回温时被幂等挡住的出冰箱记录，让它下次回温能正常落库
-- 背景：16:16:18 首次回温成功建了 AORT00008QGR，之后每次回温都被
--       「目标表已有该条码有效记录」判幂等（返回 0 + SOLDER_01），
--       设备侧把幂等当失败，反复推同一状态，最后报「已达最大回温次数」
-- 删除：AccessoryOutRefrigerator 主键 AORT00008QGR（16:16:18 首次回温那条）
-- 不动：AccessoryStir（ACCS00006FZQ）、AccessoryInRefrigerator、库存、送货明细
-- ============================================================
SET NOCOUNT ON;

DELETE FROM dbo.AccessoryOutRefrigerator WHERE AccessoryOutRefrigeratorId = N'AORT00008QGR';

PRINT N'已重置 RGFMJ000000007441 的回温记录，下次回温可正常落库';
