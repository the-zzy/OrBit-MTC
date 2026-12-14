WITH clock AS (
    -- 基板正式库 OrBitXIZC。近 7/30/90 天事件日志覆盖，只输出聚合。
    -- 文本仅在数据库内分入固定类别。返回值不含用户、机器、IP 或原文。
    SELECT CONVERT(datetime, GETDATE()) AS as_of
),
releases AS (
    SELECT 'PC' AS release_channel, RTRIM(PluginCommand) AS command,
           RTRIM(PluginName) AS plugin_name
    FROM dbo.SysPlugIn
    WHERE NULLIF(RTRIM(PluginCommand), '') IS NOT NULL
    UNION ALL
    SELECT 'OrDroid', RTRIM(OrDroidPluginCommand), RTRIM(OrDroidPluginName)
    FROM dbo.OrDroidPlugin
    WHERE NULLIF(RTRIM(OrDroidPluginCommand), '') IS NOT NULL
),
release_labels AS (
    SELECT release_channel, command, CONVERT(nvarchar(50), command) AS label, 'command' AS match_field
    FROM releases
    UNION ALL
    SELECT release_channel, command, plugin_name, 'plugin_name'
    FROM releases
    WHERE NULLIF(plugin_name, '') IS NOT NULL
),
labels AS (
    SELECT label, MIN(command) AS command,
           COUNT(DISTINCT command) AS command_count,
           CASE WHEN MAX(release_channel) = MIN(release_channel) THEN MIN(release_channel) ELSE 'both' END AS release_channel,
           CASE WHEN MIN(match_field) = MAX(match_field) THEN MIN(match_field) ELSE 'command_or_name' END AS match_field
    FROM release_labels
    GROUP BY label
),
applications AS (
    SELECT DISTINCT RTRIM(ApplicationName) AS application_name
    FROM dbo.SysApplication
),
events AS (
    SELECT e.CreateDate, c.as_of,
           CASE WHEN e.EventType IN ('1', '2', '3', '4', '5') THEN e.EventType ELSE '?' END AS severity,
           CASE WHEN label.command_count = 1 THEN label.command END AS command,
           CASE WHEN label.command_count = 1 THEN label.release_channel END AS release_candidate,
           CASE WHEN label.command_count = 1 THEN label.match_field
                WHEN label.command_count > 1 THEN 'ambiguous'
                WHEN NULLIF(LTRIM(RTRIM(e.EventObject)), '') IS NULL THEN 'blank'
                ELSE 'unmapped' END AS match_kind,
           CASE WHEN app.application_name IS NOT NULL THEN app.application_name
                WHEN e.SysApplicationName IN ('OrDroid', 'Kanban') THEN e.SysApplicationName
                WHEN NULLIF(LTRIM(RTRIM(e.SysApplicationName)), '') IS NULL THEN '(blank)'
                ELSE '(unmapped)' END AS application_name,
           CASE WHEN msg.body LIKE N'%退出登录%' OR msg.body LIKE N'%注销%' OR msg.body LIKE N'%logout%' THEN 'logout_like'
                WHEN msg.body LIKE N'%登录%' OR msg.body LIKE N'%登陆%' OR msg.body LIKE N'%login%' THEN 'login_like'
                WHEN msg.body LIKE N'%打开插件%' OR msg.body LIKE N'%开启插件%' OR msg.body LIKE N'%运行插件%'
                  OR msg.body LIKE N'%启动插件%' OR msg.body LIKE N'%open plugin%' OR msg.body LIKE N'%run plugin%' THEN 'plugin_open_like'
                WHEN msg.body LIKE N'%按钮%' OR msg.body LIKE N'%单击%' OR msg.body LIKE N'%点击%'
                  OR msg.body LIKE N'%button%' OR msg.body LIKE N'%click%' THEN 'button_like'
                ELSE 'other' END AS text_bucket
    FROM dbo.SysEventLog AS e
    CROSS JOIN clock AS c
    CROSS APPLY (VALUES (CONVERT(nvarchar(4000), e.EventLog))) AS msg(body)
    LEFT JOIN labels AS label ON label.label = LTRIM(RTRIM(e.EventObject))
    LEFT JOIN applications AS app ON app.application_name = LTRIM(RTRIM(e.SysApplicationName))
    WHERE e.CreateDate >= DATEADD(day, -90, c.as_of) AND e.CreateDate <= c.as_of
)
SELECT CASE WHEN GROUPING(severity) = 1 THEN 'total'
            WHEN GROUPING(match_kind) = 1 THEN 'application_and_severity'
            WHEN GROUPING(command) = 1 THEN 'matching_and_text'
            ELSE 'candidate_command' END AS dimension,
       severity, application_name, match_kind, text_bucket, command, release_candidate,
       MAX(as_of) AS as_of,
       MIN(CreateDate) AS first_observed, MAX(CreateDate) AS last_observed,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -7, as_of) THEN 1 ELSE 0 END)) AS rows_7d,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -30, as_of) THEN 1 ELSE 0 END)) AS rows_30d,
       COUNT_BIG(*) AS rows_90d
FROM events
GROUP BY GROUPING SETS (
    (),
    (severity, application_name),
    (severity, match_kind, text_bucket),
    (severity, match_kind, text_bucket, command, release_candidate)
)
ORDER BY dimension DESC, rows_90d DESC, severity, application_name, match_kind, text_bucket, command
OPTION (MAXDOP 1);
