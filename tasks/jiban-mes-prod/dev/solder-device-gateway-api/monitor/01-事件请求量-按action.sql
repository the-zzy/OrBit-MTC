-- ============================================================
-- 01 设备事件请求量（按 action 分组）
-- 库：jiban-mes-prod    只读    单条 SELECT，可直接走 MCP query
-- 口径：xml_tmp 里 TriggerProcedure 为两个锡膏接口过程的报文，
--       按 ID 区间取（聚簇索引 seek），区间内再按过程名过滤。
-- 判读：
--   · UploadCnt 从 0 变非 0，才说明供应商真的把事件接上了
--     （2026-12-11 现状：Upload 历史仅 35 条，最后一条 2026-10-16）
--   · action 枚举已知：FreezerSolder 入冰箱 / DefrosterSolder 出冰箱 / MixerSolder 搅拌
--     历史还有大写 FREEZER 写法，出现即说明设备侧版本不一致
--   · SnField 三种位置并存（根级 LotSN / data.LotSN / data.sn），
--     改造必须三种都兼容；这里看各占多少
--   · ReqTimeZero = 0 说明设备没传时间戳，幂等键要另想办法兜底
-- ============================================================
WITH P AS (
    SELECT 3221060 AS StartID,          -- <<当天起始ID，見 00>>
           3242388 AS EndID,            -- <<当天结束ID，見 00>>
           CAST('2026-12-11' AS date) AS Day   -- <<当天日期，用于精筛>>
),
R AS (
    SELECT x.ID,
           x.CreateDate,
           x.TriggerProcedure,
           JSON_VALUE(x.xmlcol, '$.action')                                   AS ActionRaw,
           COALESCE(JSON_VALUE(x.xmlcol, '$.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.sn'))                         AS Sn,
           CASE WHEN JSON_VALUE(x.xmlcol, '$.LotSN')       IS NOT NULL THEN 'root.LotSN'
                WHEN JSON_VALUE(x.xmlcol, '$.data.LotSN') IS NOT NULL THEN 'data.LotSN'
                WHEN JSON_VALUE(x.xmlcol, '$.data.sn')     IS NOT NULL THEN 'data.sn'
                ELSE 'none' END                                                 AS SnField,
           JSON_VALUE(x.xmlcol, '$.requestTime')                               AS ReqTime,
           JSON_VALUE(x.xmlcol, '$.userId')                                    AS UserId,
           JSON_VALUE(x.xmlcol, '$.data.station')                              AS Station
    FROM dbo.xml_tmp x
    JOIN P ON x.ID >= P.StartID AND x.ID < P.EndID
    WHERE x.TriggerProcedure IN ('API_GetSolderData', 'API_UploadSolderData')
      AND CAST(x.CreateDate AS date) = P.Day
)
SELECT R.TriggerProcedure,
       ISNULL(R.ActionRaw, N'(查询型·无 action)')                              AS Action,
       R.SnField,
       R.Station,
       COUNT(*)                                                                AS ReqCnt,
       COUNT(DISTINCT R.Sn)                                                    AS DistinctSn,
       SUM(CASE WHEN R.ReqTime IS NULL OR R.ReqTime IN ('', '0') THEN 1 ELSE 0 END) AS ReqTimeZero,
       SUM(CASE WHEN R.UserId IS NULL OR R.UserId = '' THEN 1 ELSE 0 END)      AS NoUserId,
       MIN(R.CreateDate)                                                       AS FirstTime,
       MAX(R.CreateDate)                                                       AS LastTime
FROM R
GROUP BY R.TriggerProcedure, ISNULL(R.ActionRaw, N'(查询型·无 action)'), R.SnField, R.Station
ORDER BY ReqCnt DESC, R.TriggerProcedure;
