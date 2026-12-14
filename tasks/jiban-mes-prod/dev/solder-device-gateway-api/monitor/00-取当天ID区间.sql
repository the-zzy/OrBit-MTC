-- ============================================================
-- 00 取当天 ID 区间
-- 库：jiban-mes-prod    只读
-- 用途：xml_tmp 只有 ID 聚簇主键，CreateDate / TriggerProcedure 无索引。
--       先用探针估出当天起始 ID，再取 MAX(ID) 作为结束 ID。
-- 用法：① 把下面 <<估的ID>> 换成按 README 锚点算出的估值，先跑探针
--       ② 看返回的 CreateDate，微调到当天 00:00 前后
--       ③ 跑 MAX(ID) 拿结束 ID
--       ④ 把起止 ID 填进 01~04 的 P CTE
-- ============================================================

-- ① 探针：看这个 ID 附近是什么时间
SELECT TOP 3 ID, TriggerProcedure, CreateDate
FROM dbo.xml_tmp
WHERE ID >= 3221060          -- <<估的ID>> 换成估值
ORDER BY ID;

-- ② 结束 ID（聚簇索引反向 seek，秒回）
SELECT MAX(ID) AS EndID FROM dbo.xml_tmp;

-- ③ 校验：区间内按天分布，确认没跨错
--    （跑完 ①② 填好起止 ID 再跑）
/*
WITH P AS (SELECT 3221060 AS StartID, 3242388 AS EndID)   -- <<填起止ID>>
SELECT CONVERT(varchar(10), x.CreateDate, 120) AS Day,
       COUNT(*) AS Cnt,
       MIN(x.ID) AS MinID,
       MAX(x.ID) AS MaxID
FROM dbo.xml_tmp x
JOIN P ON x.ID >= P.StartID AND x.ID < P.EndID
GROUP BY CONVERT(varchar(10), x.CreateDate, 120)
ORDER BY Day;
*/
