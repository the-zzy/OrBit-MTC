-- 回滚：PDOT 接口联调测试盘点单（数码正式库 shuma-mes-prod）
-- 2026-12-09：用户要求回滚，步骤 2 的两条 DELETE 已启用（本文件两段都会执行，可整体重复执行）
-- 步骤 1：恢复 5 台资产台账被测试改动过的列（Operator / StockTakeId / ZoneCode / NotActiver / stockCheckDate）
-- 步骤 2：删除测试明细与测试计划（按主键精确删除）

SET NOCOUNT ON;
GO

-- 步骤 1：恢复资产台账基线（测试前：Operator=1002880，StockTakeId=STA1000000UE，NotActiver=0）
UPDATE dbo.AssetDetail
SET Operator = '1002880',
    StockTakeId = 'STA1000000UE',
    ZoneCode = '20201',
    NotActiver = 0,
    stockCheckDate = '2026-05-20T10:54:40.890'
WHERE AssetNum = '2000382' AND Company = '1010';
GO

UPDATE dbo.AssetDetail
SET Operator = '1002880',
    StockTakeId = 'STA1000000UE',
    ZoneCode = '20208',
    NotActiver = 0,
    stockCheckDate = '2026-05-22T15:09:45.457'
WHERE AssetNum = '2000383' AND Company = '1010';
GO

UPDATE dbo.AssetDetail
SET Operator = '1002880',
    StockTakeId = 'STA1000000UE',
    ZoneCode = '20216',
    NotActiver = 0,
    stockCheckDate = '2026-05-20T16:26:33.630'
WHERE AssetNum = '3001185' AND Company = '1010';
GO

UPDATE dbo.AssetDetail
SET Operator = '1002880',
    StockTakeId = 'STA1000000UE',
    ZoneCode = '20201',
    NotActiver = 0,
    stockCheckDate = '2026-05-20T11:06:25.457'
WHERE AssetNum = '3001337' AND Company = '1010';
GO

UPDATE dbo.AssetDetail
SET Operator = '1002880',
    StockTakeId = 'STA1000000UE',
    ZoneCode = '20216',
    NotActiver = 0,
    stockCheckDate = '2026-05-20T16:12:36.363'
WHERE AssetNum = '3001349' AND Company = '1010';
GO

-- 步骤 2：删除测试数据（按主键精确删除；先明细后计划）
DELETE FROM dbo.StocktakeCheckList WHERE StocktakeId = 'STA1000000UZ';
GO
DELETE FROM dbo.Stocktake WHERE StocktakeId = 'STA1000000UZ';
GO
