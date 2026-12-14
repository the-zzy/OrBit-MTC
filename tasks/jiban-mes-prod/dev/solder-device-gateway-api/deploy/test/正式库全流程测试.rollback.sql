-- ============================================================
-- 正式库全流程测试 回滚脚本（由人工执行，本工具不执行删除）
-- 只清理测试条码 TEST-SOLDER-0001 相关的行，不动任何真实锡膏数据
-- ============================================================

DELETE FROM dbo.AccessoryPlantEmptyRecoveryBottle WHERE AccessoryBarcodeScan = N'TEST-SOLDER-0001';
DELETE FROM dbo.AccessoryStir                    WHERE AccessoryBarcodeScan = N'TEST-SOLDER-0001';
DELETE FROM dbo.AccessoryOutRefrigerator         WHERE AccessoryBarcodeScan = N'TEST-SOLDER-0001';
DELETE FROM dbo.AccessoryInRefrigerator          WHERE AccessoryBarcodeScan = N'TEST-SOLDER-0001';
DELETE FROM dbo.VendorDeliveryItemLot            WHERE LotSN = N'TEST-SOLDER-0001' AND Remark = N'锡膏设备网关正式库测试数据，可回滚';
DELETE FROM dbo.WW_RMInventory                   WHERE WWId = N'TST000000001';

-- 留痕表 SolderDeviceApiLog 与 xml_tmp 的测试记录保留（审计用），如需清理：
-- DELETE FROM dbo.SolderDeviceApiLog WHERE AccessoryBarcodeScan = N'TEST-SOLDER-0001';
