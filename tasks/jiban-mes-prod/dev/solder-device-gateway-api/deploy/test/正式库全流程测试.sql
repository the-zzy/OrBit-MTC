-- ============================================================
-- 锡膏设备网关 正式库全流程测试（2026-12-11）
-- 库：jiban-mes-prod（正式）
-- 用专用测试条码 TEST-SOLDER-0001，不动任何真实锡膏数据
-- 每个步骤的结果都落在 dbo.SolderDeviceApiLog（Action / IsSuccess / ErrorCode / Message / TargetTable / TargetPKId）
-- 回滚语句见同目录 正式库全流程测试.rollback.sql（由人工执行）
-- ============================================================
SET NOCOUNT ON;

DECLARE @msg  NVARCHAR(MAX) = N'';
DECLARE @json NVARCHAR(MAX) = N'';
DECLARE @sn   NVARCHAR(100) = N'TEST-SOLDER-0001';

PRINT N'=== 0. 造测试条码（库存 + 送货明细） ===';
IF NOT EXISTS (SELECT 1 FROM dbo.WW_RMInventory WHERE LotSN = @sn)
    INSERT INTO dbo.WW_RMInventory (WWId, LotSN, ProductId, ProductionDateCode, ProductionLotNO, LotQty, remark)
    VALUES (N'TST000000001', @sn, N'PRD100005E77', N'20261211', N'26121101', 500, N'锡膏设备网关正式库测试数据，可回滚');

IF NOT EXISTS (SELECT 1 FROM dbo.VendorDeliveryItemLot WHERE LotSN = @sn)
    INSERT INTO dbo.VendorDeliveryItemLot (LotSN, Productid, ProductionDateCode, ProductionLotNO, LotQty, Remark)
    VALUES (@sn, N'PRD100005E77', N'20261211', N'26121101', 500, N'锡膏设备网关正式库测试数据，可回滚');

PRINT N'=== 1. 查询（期望 SOLDER_00，返回 4 字段） ===';
SET @msg = N'';
SET @json = N'{"LotSN":"TEST-SOLDER-0001","language":2,"requestTime":0}';
EXEC dbo.API_GetSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 2. 入库 首次（期望 SOLDER_00 成功入冰箱，AccessoryInRefrigerator +1） ===';
SET @msg = N'';
SET @json = N'{"action":"FreezerSolder","data":{"location":"TT01","sn":"TEST-SOLDER-0001","stage":"A1","station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":"2026-12-11T16:00:00","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 3. 入库 重复（5 分钟窗内，期望 SOLDER_01 幂等，不增行） ===';
SET @msg = N'';
SET @json = N'{"action":"FreezerSolder","data":{"location":"TT01","sn":"TEST-SOLDER-0001","stage":"A1","station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":"2026-12-11T16:00:05","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 4. 回温（期望 SOLDER_00 成功出冰箱，AccessoryOutRefrigerator +1，入冰箱 IsOut=1） ===';
SET @msg = N'';
SET @json = N'{"action":"DefrosterSolder","data":{"location":"TT02","sn":"TEST-SOLDER-0001","stage":"BB","station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":"2026-12-11T16:01:00","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 5. 回温 重复（期望 SOLDER_01 幂等，不增行） ===';
SET @msg = N'';
SET @json = N'{"action":"DefrosterSolder","data":{"location":"TT02","sn":"TEST-SOLDER-0001","stage":"BB","station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":"2026-12-11T16:01:05","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 6. 搅拌（期望 SOLDER_00 成功搅拌，AccessoryStir +1） ===';
SET @msg = N'';
SET @json = N'{"action":"MixerSolder","data":{"stage":"CC","station":"F138","systemId":"1","userId":"2111872","sn":"TEST-SOLDER-0001"},"language":2,"requestTime":"2026-12-11T16:02:00","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 7. 搅拌 重复（期望 SOLDER_01 幂等，不增行） ===';
SET @msg = N'';
SET @json = N'{"action":"MixerSolder","data":{"stage":"CC","station":"F138","systemId":"1","userId":"2111872","sn":"TEST-SOLDER-0001"},"language":2,"requestTime":"2026-12-11T16:02:05","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 8. 再次入库（把入冰箱记录改到 10 分钟前，期望 SOLDER_00 成功再次入冰箱，不新增行，出冰箱记录 IsCancel=1） ===';
UPDATE dbo.AccessoryInRefrigerator
SET CreateDate = DATEADD(MINUTE, -10, GETDATE())
WHERE AccessoryBarcodeScan = @sn AND IsCancel = 0;

SET @msg = N'';
SET @json = N'{"action":"FreezerSolder","data":{"location":"TT01","sn":"TEST-SOLDER-0001","stage":"A1","station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":"2026-12-11T16:03:00","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 9. 空瓶卡控（插一条车间空瓶回收，期望 Get 与入库都返回 SOLDER_24） ===';
IF NOT EXISTS (SELECT 1 FROM dbo.AccessoryPlantEmptyRecoveryBottle WHERE AccessoryBarcodeScan = @sn)
    INSERT INTO dbo.AccessoryPlantEmptyRecoveryBottle
        (AccessoryPlantEmptyRecoveryBottleId, AccessoryBarcodeScan, ProductId, ScanOperator, WorkcenterId, ReplaceNewFlag)
    VALUES (N'TST000000002', @sn, N'PRD100005E77', N'2111872', N'', 0);

SET @msg = N'';
SET @json = N'{"LotSN":"TEST-SOLDER-0001","language":2,"requestTime":0}';
EXEC dbo.API_GetSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

SET @msg = N'';
SET @json = N'{"action":"FreezerSolder","data":{"location":"TT01","sn":"TEST-SOLDER-0001","stage":"A1","station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":"2026-12-11T16:04:00","userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;

PRINT N'=== 10. 错误路径 ===';
SET @msg = N'';
SET @json = N'{"action":"MixerSolder","data":{"sn":"TEST-NOT-EXIST-001","station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":0,"userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;   -- 期望 SOLDER_16 批号不存在

SET @msg = N'';
SET @json = N'{"action":"ReflowSolder","data":{"sn":"TEST-SOLDER-0001","systemId":"1","userId":"2111872","reflowStage":"A1"},"language":0,"requestTime":0,"userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;   -- 期望 SOLDER_05 未知动作（回焊暂未支持）

SET @msg = N'';
SET @json = N'{"action":"MixerSolder","data":{"station":"F138","systemId":"1","userId":"2111872"},"language":2,"requestTime":0,"userId":"2111872"}';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;   -- 期望 SOLDER_04 条码为空

SET @msg = N'';
SET @json = N'';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;   -- 期望 SOLDER_02 参数为空

SET @msg = N'';
SET @json = N'not json';
EXEC dbo.API_UploadSolderData @I_ReturnMessage = @msg OUTPUT, @InputParParameter = @json;
PRINT @msg;   -- 期望 SOLDER_03 非 JSON

PRINT N'=== 11. 落库结果 ===';
SELECT N'InFridge' AS src, AccessoryInRefrigeratorId AS pk, ProductId, ScanOperator, ResourceId, UserId, IsOut AS flag, IsCancel, CreateDate
FROM dbo.AccessoryInRefrigerator WHERE AccessoryBarcodeScan = @sn
UNION ALL
SELECT N'OutFridge', AccessoryOutRefrigeratorId, ProductId, ScanOperator, ResourceId, UserId, IsUsed, IsCancel, CreateDate
FROM dbo.AccessoryOutRefrigerator WHERE AccessoryBarcodeScan = @sn
UNION ALL
SELECT N'Stir', AccessoryStirId, ProductId, ScanOperator, ResourceId, UserId, BottleIsReturn, IsCancel, CreateDate
FROM dbo.AccessoryStir WHERE AccessoryBarcodeScan = @sn
UNION ALL
SELECT N'PlantEmpty', AccessoryPlantEmptyRecoveryBottleId, ProductId, ScanOperator, ResourceId, UserId, ReplaceNewFlag, IsCancel, CreateDate
FROM dbo.AccessoryPlantEmptyRecoveryBottle WHERE AccessoryBarcodeScan = @sn;
