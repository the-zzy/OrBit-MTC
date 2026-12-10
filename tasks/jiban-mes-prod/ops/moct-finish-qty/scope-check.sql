-- 异常数据范围排查（只读，未执行）
-- 库：jiban-mes-prod  表：DCBotMinScan（P0：约 7129 万行 / 17.5 GB）
-- 目的：看其它工单是否也有「同一批号重复多行」和「记到别的工单下」的情况
-- 需用户逐条授权后再执行。

-- 1. 抽样：今天 11:00–11:10 的记录按工单 + 面别看 行数 / 不同批号数
--    走 IX_DCBotMinScan_CreateDate；MOId、Side、LotSN 不在索引里，需要回表，10 分钟窗口量可控
SELECT MOId, Side,
       COUNT(*) AS RowCnt,
       COUNT(DISTINCT LotSN) AS DistinctLotSN,
       SUM(CASE WHEN LotId = '' THEN 1 ELSE 0 END) AS BlankLotIdRows
FROM dbo.DCBotMinScan
WHERE CreateDate >= '2026-12-10 11:00' AND CreateDate < '2026-12-10 11:10'
GROUP BY MOId, Side
ORDER BY RowCnt DESC;

-- 2. 同一抽样窗口里，带 LotId 的记录（批号在 Lot 表里）按批号看重复次数
--    重复多行的批号说明同一批号被扫了多次
SELECT MOId, Side, LotSN,
       COUNT(*) AS RowCnt,
       MAX(FrameQnty) AS MaxFrameQnty,
       MIN(CreateDate) AS FirstScan,
       MAX(CreateDate) AS LastScan
FROM dbo.DCBotMinScan
WHERE CreateDate >= '2026-12-10 11:00' AND CreateDate < '2026-12-10 11:10'
  AND LotId <> ''
GROUP BY MOId, Side, LotSN
ORDER BY RowCnt DESC;

-- 3. 误记检查（指定工单）：本工单 B 面里，批号在 Lot 表中且 Lot 自己的工单与记录工单不一致的行
--    Lot 也是 P0 表，需要授权；把 @MOId 换成要核对的工单
SELECT a.LotSN, a.MOId AS RecordedMOId, b.MOId AS LotMOId, a.FrameQnty, a.CreateDate
FROM dbo.DCBotMinScan a
INNER JOIN dbo.Lot b WITH (NOLOCK) ON b.LotSN = a.LotSN
WHERE a.MOId = 'MOD10000KHYA' AND a.Side = 'B'
  AND b.MOId <> a.MOId
ORDER BY a.CreateDate;
