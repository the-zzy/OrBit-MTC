WITH clock AS (
    -- 取消息开头 200 字，输出按命令聚合的固定动作词；不导出消息原文。
    SELECT CONVERT(datetime, GETDATE()) AS as_of
),
releases AS (
    SELECT 'PC' AS release_channel, RTRIM(PluginCommand) AS command, RTRIM(PluginName) AS plugin_name
    FROM dbo.SysPlugIn
    UNION ALL
    SELECT 'OrDroid', RTRIM(OrDroidPluginCommand), RTRIM(OrDroidPluginName)
    FROM dbo.OrDroidPlugin
),
labels AS (
    SELECT v.label, MIN(r.command) AS command,
           CASE WHEN MIN(r.release_channel) = MAX(r.release_channel) THEN MIN(r.release_channel) ELSE 'both' END AS release_candidate
    FROM releases AS r
    CROSS APPLY (VALUES (r.command), (r.plugin_name)) AS v(label)
    WHERE NULLIF(r.command, '') IS NOT NULL AND NULLIF(v.label, '') IS NOT NULL
    GROUP BY v.label
    HAVING COUNT(DISTINCT r.command) = 1
),
events AS (
    SELECT c.as_of, e.CreateDate, l.command, l.release_candidate,
           CONVERT(nvarchar(200), e.EventLog) AS body
    FROM dbo.SysEventLog AS e
    CROSS JOIN clock AS c
    JOIN labels AS l ON l.label = LTRIM(RTRIM(e.EventObject))
    WHERE e.CreateDate BETWEEN DATEADD(day, -90, c.as_of) AND c.as_of AND e.EventType = '1'
),
classified AS (
    SELECT as_of, CreateDate, command, release_candidate,
           CASE WHEN CHARINDEX(N'插件', body) > 0 AND CHARINDEX(N'打开', body) > 0 THEN 1 ELSE 0 END AS open_match,
           CASE WHEN CHARINDEX(N'插件', body) > 0 AND CHARINDEX(N'关闭', body) > 0 THEN 1 ELSE 0 END AS close_match,
           CASE WHEN CHARINDEX(N'插件', body) > 0 AND CHARINDEX(N'加载', body) > 0 THEN 1 ELSE 0 END AS load_match,
           CASE WHEN CHARINDEX(N'插件', body) > 0 AND CHARINDEX(N'启动', body) > 0 THEN 1 ELSE 0 END AS start_match,
           CASE WHEN CHARINDEX(N'失败', body) > 0 OR CHARINDEX(N'错误', body) > 0 THEN 1 ELSE 0 END AS failure_word
    FROM events
)
SELECT command, release_candidate, MAX(as_of) AS as_of,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -7, as_of) THEN open_match ELSE 0 END)) AS open_7d,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -30, as_of) THEN open_match ELSE 0 END)) AS open_30d,
       SUM(CONVERT(bigint, open_match)) AS open_90d,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -7, as_of) THEN close_match ELSE 0 END)) AS close_7d,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -30, as_of) THEN close_match ELSE 0 END)) AS close_30d,
       SUM(CONVERT(bigint, close_match)) AS close_90d,
       SUM(CONVERT(bigint, load_match)) AS load_90d,
       SUM(CONVERT(bigint, start_match)) AS start_90d,
       SUM(CONVERT(bigint, CASE WHEN open_match = 1 AND close_match = 1 THEN 1 ELSE 0 END)) AS open_and_close_90d,
       SUM(CONVERT(bigint, CASE WHEN open_match = 1 AND failure_word = 1 THEN 1 ELSE 0 END)) AS open_and_failure_word_90d,
       COUNT_BIG(*) AS rows_90d
FROM classified
GROUP BY command, release_candidate
ORDER BY open_90d DESC, close_90d DESC, rows_90d DESC, command
OPTION (MAXDOP 1);
