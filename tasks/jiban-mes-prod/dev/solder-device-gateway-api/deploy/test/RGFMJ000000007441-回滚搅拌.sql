-- ============================================================
-- RGFMJ000000007441 回滚全部设备测试记录（2026-12-11）
-- 用途：删除供应商测试在该条码上产生的全部业务记录，条码回到测试前状态
--   入冰箱 AIFT00008F2N（16:40:15 回流落库）
--   出冰箱 AORT00008QGR（16:16:18 回温落库，IsUsed 已被回流置 1）
--   搅拌   ACCS00006FZQ（16:22:11 搅拌落库）
-- 不动：库存 WW_RMInventory、送货明细 VendorDeliveryItemLot（真实数据）
--       留痕表 SolderDeviceApiLog 与 xml_tmp（审计用）
-- 该条码测试前没有任何人工记录，删除后即恢复原状
-- ============================================================
SET NOCOUNT ON;

DELETE FROM dbo.AccessoryStir            WHERE AccessoryBarcodeScan = N'RGFMJ000000007441';
DELETE FROM dbo.AccessoryOutRefrigerator WHERE AccessoryBarcodeScan = N'RGFMJ000000007441';
DELETE FROM dbo.AccessoryInRefrigerator  WHERE AccessoryBarcodeScan = N'RGFMJ000000007441';

PRINT N'已删除 RGFMJ000000007441 的全部设备测试记录（入冰箱 / 出冰箱 / 搅拌）';
