-- 工单清尾完成数量 5308 构成排查（只读）
-- 库：jiban-mes-prod  表：DCStoveStationScan（P0：约 1.68 亿行 / 12.5 GB）
-- 工单：MOD10000KHYA（MOName 001011282709）  线体：WKC100000053（S02）
-- 全部带 MOId + WorkcenterId 等值条件，走 IX_MOId_WorkcenterId（覆盖 DCStoveStationScanId, LotId, ProductId, Side, DefectCode, CreateDate）
-- 未执行，等用户逐条授权。

-- 1. 总量与去重口径（对应页面「完成数量」= COUNT(DISTINCT LotId)）
SELECT COUNT(*) AS Rows,
       COUNT(DISTINCT LotId) AS DistinctLotId,
       COUNT(DISTINCT LotSN) AS DistinctLotSN,
       MIN(CreateDate) AS FirstScan,
       MAX(CreateDate) AS LastScan
FROM dbo.DCStoveStationScan
WHERE MOId = 'MOD10000KHYA' AND WorkcenterId = 'WKC100000053';

-- 2. 按日期分布：看是不是某几天集中多扫
SELECT CONVERT(date, CreateDate) AS ScanDate,
       COUNT(*) AS Rows,
       COUNT(DISTINCT LotId) AS DistinctLotId
FROM dbo.DCStoveStationScan
WHERE MOId = 'MOD10000KHYA' AND WorkcenterId = 'WKC100000053'
GROUP BY CONVERT(date, CreateDate)
ORDER BY ScanDate;

-- 3. 按产品 / A-B 面 / 是否清尾分布：看有没有别的产品或别的面混进这张工单
SELECT ProductId, Side, IsClear,
       COUNT(*) AS Rows,
       COUNT(DISTINCT LotId) AS DistinctLotId
FROM dbo.DCStoveStationScan
WHERE MOId = 'MOD10000KHYA' AND WorkcenterId = 'WKC100000053'
GROUP BY ProductId, Side, IsClear;

-- 4. 按批号前 14 位（工单号-流水）分布：看流水段是否超过 3000，或有多段流水
--    走 IX_MOId_Side（MOId, Side → LotSN），需回表取 WorkcenterId
SELECT LEFT(LotSN, 14) AS LotSNPrefix,
       COUNT(*) AS Rows,
       COUNT(DISTINCT LotId) AS DistinctLotId,
       MIN(CreateDate) AS FirstScan,
       MAX(CreateDate) AS LastScan
FROM dbo.DCStoveStationScan
WHERE MOId = 'MOD10000KHYA' AND WorkcenterId = 'WKC100000053'
GROUP BY LEFT(LotSN, 14)
ORDER BY LotSNPrefix;
