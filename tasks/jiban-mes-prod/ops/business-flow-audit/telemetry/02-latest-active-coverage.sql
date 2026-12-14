WITH clock AS (
    -- 两张表记录末次活动。只输出按功能聚合的账号、资源行数。
    SELECT CONVERT(datetime, GETDATE()) AS as_of
),
releases AS (
    SELECT 'PC' AS release_channel, RTRIM(PluginCommand) AS command,
           RTRIM(PluginName) AS plugin_name, RTRIM(PluginId) AS plugin_id
    FROM dbo.SysPlugIn
    WHERE NULLIF(RTRIM(PluginCommand), '') IS NOT NULL
    UNION ALL
    SELECT 'OrDroid', RTRIM(OrDroidPluginCommand), RTRIM(OrDroidPluginName), RTRIM(OrDroidPluginId)
    FROM dbo.OrDroidPlugin
    WHERE NULLIF(RTRIM(OrDroidPluginCommand), '') IS NOT NULL
),
release_labels AS (
    SELECT r.release_channel, r.command, v.label, v.label_kind
    FROM releases AS r
    CROSS APPLY (VALUES (r.command, 'command'), (r.plugin_name, 'plugin_name'), (r.plugin_id, 'plugin_id')) AS v(label, label_kind)
    WHERE NULLIF(v.label, '') IS NOT NULL
),
labels AS (
    SELECT label, MIN(command) AS command, COUNT(DISTINCT command) AS command_count,
           CASE WHEN MIN(release_channel) = MAX(release_channel) THEN MIN(release_channel) ELSE 'both' END AS release_channel,
           CASE WHEN MIN(label_kind) = MAX(label_kind) THEN MIN(label_kind) ELSE 'multiple' END AS label_kind
    FROM release_labels
    GROUP BY label
),
last_activity AS (
    SELECT 'account' AS record_kind, LatestActiveDate, LatestActivePlugin
    FROM dbo.SysUser
    UNION ALL
    SELECT 'resource', LatestActiveDate, LatestActivePlugin
    FROM dbo.Resource
),
mapped AS (
    SELECT a.record_kind, a.LatestActiveDate, c.as_of,
           CASE WHEN l.command_count = 1 THEN l.command END AS command,
           CASE WHEN l.command_count = 1 THEN l.release_channel END AS release_candidate,
           CASE WHEN l.command_count = 1 THEN l.label_kind
                WHEN l.command_count > 1 THEN 'ambiguous'
                WHEN NULLIF(LTRIM(RTRIM(a.LatestActivePlugin)), '') IS NULL THEN 'blank'
                ELSE 'unmapped' END AS match_kind
    FROM last_activity AS a
    CROSS JOIN clock AS c
    LEFT JOIN labels AS l ON l.label = LTRIM(RTRIM(a.LatestActivePlugin))
    WHERE a.LatestActiveDate >= DATEADD(day, -90, c.as_of) AND a.LatestActiveDate <= c.as_of
)
SELECT CASE WHEN GROUPING(match_kind) = 1 THEN 'total'
            WHEN GROUPING(command) = 1 THEN 'match'
            ELSE 'candidate_command' END AS dimension,
       record_kind, match_kind, command, release_candidate, MAX(as_of) AS as_of,
       MIN(LatestActiveDate) AS first_observed, MAX(LatestActiveDate) AS last_observed,
       SUM(CONVERT(bigint, CASE WHEN LatestActiveDate >= DATEADD(day, -7, as_of) THEN 1 ELSE 0 END)) AS rows_7d,
       SUM(CONVERT(bigint, CASE WHEN LatestActiveDate >= DATEADD(day, -30, as_of) THEN 1 ELSE 0 END)) AS rows_30d,
       COUNT_BIG(*) AS rows_90d
FROM mapped
GROUP BY GROUPING SETS (
    (record_kind),
    (record_kind, match_kind),
    (record_kind, match_kind, release_candidate, command)
)
ORDER BY dimension DESC, rows_90d DESC, record_kind, command
OPTION (MAXDOP 1);
