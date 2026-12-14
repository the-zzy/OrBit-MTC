-- 2026-12-12 基板正式（jiban-mes-prod, 172.16.9.111 / OrBitXIZC）
-- 案例：调拨单 DB2612110006 被并发同步两次，产生双头 VDD10001N09O / VDD10001N09P
-- 已执行（table_update 按主键，逐条预览后执行）

-- 1. 两个批号从重复头 P 改挂回首个头 O 的行（O 行已挂送货单定义 VDRS00008KNY）
UPDATE dbo.VendorDeliveryItemLot
SET VendorDeliveryItemId = 'VDI10026UYZG',
    VendorDeliveryResid = 'VDRS00008KNY',
    VendorDeliveryResItemid = 'VDRI0000LFQM'
WHERE VendorDeliveryItemLotId IN ('VDIL001APK5A', 'VDIL001APK5B');
-- 影响 2 行

-- 2. 作废重复头 P 及其行（基板约定 DeleteFlag='X'）
UPDATE dbo.VendorDelivery
SET DeleteFlag = 'X'
WHERE VendorDeliveryId = 'VDD10001N09P';
-- 影响 1 行

UPDATE dbo.VendorDeliveryItem
SET DeleteFlag = 'X'
WHERE VendorDeliveryId = 'VDD10001N09P';
-- 影响 1 行
