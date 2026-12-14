-- ============================================================
-- 10 拉取锡膏接口请求报文（带类型解析）
-- 库：jiban-mes-prod    只读
-- ⚠️ xml_tmp 约 972 万行 / 82 GB，只有 ID 聚簇主键，
--    CreateDate 与 TriggerProcedure 都没有索引 —— 必须先定 ID 区间再过滤，
--    严禁 WHERE TriggerProcedure = '...' 全表扫。
-- 用法：先跑 ① 定区间，把起止 ID 填进 ②③ 的 P CTE。
-- ============================================================


-- ------------------------------------------------------------
-- ① 探针：估一个起始 ID，看它附近是什么时间
--    估法：起始ID ≈ 最近锚点 + 天数差 × 40000（锚点见 README）
--    12-05=2901549  12-06=2976329  12-07=3035515  12-08=3092076
--    12-09=3145590  12-10=3184546  12-11=3221060
-- ------------------------------------------------------------
SELECT TOP 3 ID, TriggerProcedure, CreateDate
FROM dbo.xml_tmp
WHERE ID >= 3221060            -- <<换成估值>>
ORDER BY ID;

SELECT MAX(ID) AS EndID FROM dbo.xml_tmp;


-- ------------------------------------------------------------
-- ② 报文明细 + 类型解析（单条 SELECT，可直接走 MCP query）
--    每条报文解析出：类型 / action / 条码 / 条码字段位置 / requestTime 形态 / 工号 / 工位
-- ------------------------------------------------------------
WITH P AS (
    SELECT 3221060 AS StartID,                -- <<当天起始ID>>
           3243268 AS EndID,                  -- <<当天结束ID>>
           CAST('2026-12-11' AS date) AS Day  -- <<当天日期，用于精筛>>
),
R AS (
    SELECT x.ID,
           x.CreateDate,
           x.TriggerProcedure,
           JSON_VALUE(x.xmlcol, '$.action')                                        AS Action,
           COALESCE(JSON_VALUE(x.xmlcol, '$.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.sn'))                              AS Sn,
           CASE WHEN JSON_VALUE(x.xmlcol, '$.LotSN')       IS NOT NULL THEN 'root.LotSN'
                WHEN JSON_VALUE(x.xmlcol, '$.data.LotSN') IS NOT NULL THEN 'data.LotSN'
                WHEN JSON_VALUE(x.xmlcol, '$.data.sn')     IS NOT NULL THEN 'data.sn'
                ELSE '(无条码)' END                                                 AS SnPos,
           JSON_VALUE(x.xmlcol, '$.requestTime')                                    AS ReqTimeRaw,
           JSON_VALUE(x.xmlcol, '$.userId')                                         AS UserId,
           JSON_VALUE(x.xmlcol, '$.data.station')                                   AS Station,
           JSON_VALUE(x.xmlcol, '$.data.location')                                  AS Location,
           JSON_VALUE(x.xmlcol, '$.data.stage')                                     AS Stage,
           JSON_VALUE(x.xmlcol, '$.language')                                       AS Language,
           x.xmlcol                                                                  AS Payload
    FROM dbo.xml_tmp x
    JOIN P ON x.ID >= P.StartID AND x.ID < P.EndID
    WHERE x.TriggerProcedure IN ('API_GetSolderData', 'API_UploadSolderData')
      AND CAST(x.CreateDate AS date) = P.Day
)
SELECT R.ID,
       R.CreateDate,
       R.TriggerProcedure,
       CASE WHEN R.Action IS NULL THEN N'查询型' ELSE N'事件型' END                 AS ReqType,
       R.Action,
       R.Sn,
       R.SnPos,
       CASE WHEN R.ReqTimeRaw IS NULL            THEN N'(缺)'
            WHEN R.ReqTimeRaw IN ('', '0')       THEN N'0/空'
            ELSE N'ISO时间戳' END                                                AS ReqTimeKind,
       R.UserId,
       R.Station,
       R.Location,
       R.Stage,
       R.Language,
       R.Payload
FROM R
ORDER BY R.ID;


-- ------------------------------------------------------------
-- ③ 按类型汇总（看设备侧今天在干什么）
-- ------------------------------------------------------------
WITH P AS (
    SELECT 3221060 AS StartID, 3243268 AS EndID, CAST('2026-12-11' AS date) AS Day
),
R AS (
    SELECT x.TriggerProcedure,
           JSON_VALUE(x.xmlcol, '$.action') AS Action,
           CASE WHEN JSON_VALUE(x.xmlcol, '$.LotSN')       IS NOT NULL THEN 'root.LotSN'
                WHEN JSON_VALUE(x.xmlcol, '$.data.LotSN') IS NOT NULL THEN 'data.LotSN'
                WHEN JSON_VALUE(x.xmlcol, '$.data.sn')     IS NOT NULL THEN 'data.sn'
                ELSE '(无条码)' END AS SnPos,
           COALESCE(JSON_VALUE(x.xmlcol, '$.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.sn')) AS Sn,
           JSON_VALUE(x.xmlcol, '$.requestTime') AS ReqTimeRaw,
           JSON_VALUE(x.xmlcol, '$.userId')      AS UserId,
           x.CreateDate
    FROM dbo.xml_tmp x
    JOIN P ON x.ID >= P.StartID AND x.ID < P.EndID
    WHERE x.TriggerProcedure IN ('API_GetSolderData', 'API_UploadSolderData')
      AND CAST(x.CreateDate AS date) = P.Day
)
SELECT R.TriggerProcedure,
       ISNULL(R.Action, N'(查询型·无 action)')                                     AS Action,
       R.SnPos,
       COUNT(*)                                                                     AS ReqCnt,
       COUNT(DISTINCT R.Sn)                                                         AS DistinctSn,
       SUM(CASE WHEN R.ReqTimeRaw IS NULL OR R.ReqTimeRaw IN ('', '0') THEN 1 ELSE 0 END) AS ReqTimeZero,
       SUM(CASE WHEN R.UserId IS NULL OR R.UserId = '' THEN 1 ELSE 0 END)           AS NoUserId,
       MIN(R.CreateDate)                                                            AS FirstTime,
       MAX(R.CreateDate)                                                            AS LastTime
FROM R
GROUP BY R.TriggerProcedure, ISNULL(R.Action, N'(查询型·无 action)'), R.SnPos
ORDER BY ReqCnt DESC, R.TriggerProcedure;


-- ------------------------------------------------------------
-- ④ 全量导出（SSMS 里跑；分块只读 ID 列，命中后再回表取报文）
--    跑完 SELECT * FROM #req ORDER BY ID 看结果
--    ⚠️ 每块 5 万行、只取 ID 列（不碰 xmlcol 这个 LOB），全表约 65 块
-- ------------------------------------------------------------
/*
SET NOCOUNT ON;

IF OBJECT_ID('tempdb..#ids') IS NOT NULL DROP TABLE #ids;
IF OBJECT_ID('tempdb..#req') IS NOT NULL DROP TABLE #req;
CREATE TABLE #ids (ID INT PRIMARY KEY);
CREATE TABLE #req (ID INT, TriggerProcedure NVARCHAR(100), CreateDate DATETIME, Payload NVARCHAR(MAX));

DECLARE @lo INT = 1, @hi INT, @max INT;
SELECT @max = MAX(ID) FROM dbo.xml_tmp;

WHILE @lo <= @max
BEGIN
    SET @hi = @lo + 50000;
    INSERT INTO #ids (ID)
    SELECT ID FROM dbo.xml_tmp
    WHERE ID >= @lo AND ID < @hi
      AND TriggerProcedure IN ('API_GetSolderData', 'API_UploadSolderData');
    SET @lo = @hi;
END

INSERT INTO #req (ID, TriggerProcedure, CreateDate, Payload)
SELECT x.ID, x.TriggerProcedure, x.CreateDate, x.xmlcol
FROM dbo.xml_tmp x
JOIN #ids i ON i.ID = x.ID;

SELECT ID, TriggerProcedure, CreateDate, Payload FROM #req ORDER BY ID;
*/
