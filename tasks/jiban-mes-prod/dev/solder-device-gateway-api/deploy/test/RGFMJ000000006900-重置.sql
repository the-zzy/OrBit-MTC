-- ============================================================
-- RGFMJ000000006900 重置（2026-12-11）
-- 用途：清掉这瓶锡膏的入冰箱 / 出冰箱人工记录，供供应商设备在正式库从头测试
-- 备份与还原：同目录 RGFMJ000000006900-备份与还原.sql
-- 只删这两条主键，不动库存 WW_RMInventory 与送货 VendorDeliveryItemLot
-- ============================================================
SET NOCOUNT ON;

DELETE FROM dbo.AccessoryOutRefrigerator WHERE AccessoryOutRefrigeratorId = N'AORT00008QGK';
DELETE FROM dbo.AccessoryInRefrigerator  WHERE AccessoryInRefrigeratorId  = N'AIFT00008EZK';

PRINT N'重置完成：RGFMJ000000006900 的入冰箱 / 出冰箱记录已删除，库存与送货明细保留';
