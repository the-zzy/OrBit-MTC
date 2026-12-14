-- ============================================================
-- RGFMJ000000006900 撤回第一遍测试记录（2026-12-11）
-- 用途：清掉供应商第一遍测试产生的出冰箱 / 搅拌记录，让条码回到「干净可用」状态，供第二遍测试
-- 不动：库存 WW_RMInventory、送货明细 VendorDeliveryItemLot、原始人工记录备份
-- 原始人工记录（12-10 入冰箱 AIFT00008EZK、15:16 出冰箱 AORT00008QGK）仍处于已删除状态，
--       备份在同目录 RGFMJ000000006900-备份与还原.sql，第二遍测试结束后再还原
-- ============================================================
SET NOCOUNT ON;

DELETE FROM dbo.AccessoryStir            WHERE AccessoryStirId            = N'ACCS00006FZM';
DELETE FROM dbo.AccessoryOutRefrigerator WHERE AccessoryOutRefrigeratorId = N'AORT00008QGO';

PRINT N'撤回完成：RGFMJ000000006900 的测试记录已清除，可开始第二遍测试';
