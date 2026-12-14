WITH clock AS (
    -- 仅用关键词计数和配置标签，日志文本在数据库内比较。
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
    SELECT v.label, COUNT(DISTINCT r.command) AS command_count,
           CASE WHEN MIN(r.release_channel) = MAX(r.release_channel) THEN MIN(r.release_channel) ELSE 'both' END AS release_candidate
    FROM releases AS r
    CROSS APPLY (VALUES (r.command), (r.plugin_name)) AS v(label)
    WHERE NULLIF(r.command, '') IS NOT NULL AND NULLIF(v.label, '') IS NOT NULL
    GROUP BY v.label
),
events AS (
    SELECT c.as_of, e.CreateDate, e.EventType,
           CASE WHEN e.SysApplicationName IN ('MES','WMS','OrDroid','MODELING','EAM') THEN e.SysApplicationName ELSE '(other)' END AS app_label,
           CASE WHEN l.command_count = 1 THEN l.release_candidate
                WHEN l.command_count > 1 THEN 'ambiguous' ELSE 'unmapped' END AS release_candidate,
           CONVERT(nvarchar(4000), e.EventLog) AS body
    FROM dbo.SysEventLog AS e
    CROSS JOIN clock AS c
    LEFT JOIN labels AS l ON l.label = LTRIM(RTRIM(e.EventObject))
    WHERE e.CreateDate BETWEEN DATEADD(day, -90, c.as_of) AND c.as_of
)
SELECT CASE WHEN GROUPING(EventType) = 1 THEN 'total'
            WHEN GROUPING(app_label) = 1 THEN 'severity_and_attribution'
            ELSE 'application_and_attribution' END AS dimension,
       app_label, release_candidate, EventType,
       MAX(as_of) AS as_of,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -7, as_of) THEN 1 ELSE 0 END)) AS rows_7d,
       SUM(CONVERT(bigint, CASE WHEN CreateDate >= DATEADD(day, -30, as_of) THEN 1 ELSE 0 END)) AS rows_30d,
       COUNT_BIG(*) AS rows_90d,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%插件%' OR body LIKE N'%plugin%' THEN 1 ELSE 0 END)) AS plugin_word_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%功能%' OR body LIKE N'%function%' THEN 1 ELSE 0 END)) AS function_word_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%打开%' OR body LIKE N'%启动%' OR body LIKE N'%加载%' OR body LIKE N'%launch%' THEN 1 ELSE 0 END)) AS open_word_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%打开%插件%' OR body LIKE N'%打开%功能%' OR body LIKE N'%启动%插件%' OR body LIKE N'%启动%功能%'
                                  OR body LIKE N'%加载%插件%' OR body LIKE N'%加载%功能%' OR body LIKE N'%open%plugin%' OR body LIKE N'%launch%plugin%'
                               THEN 1 ELSE 0 END)) AS open_combo_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%关闭%插件%' OR body LIKE N'%关闭%功能%' OR body LIKE N'%close%plugin%' THEN 1 ELSE 0 END)) AS close_combo_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%执行%' OR body LIKE N'%调用%' OR body LIKE N'%运行%' OR body LIKE N'%execute%' THEN 1 ELSE 0 END)) AS execute_word_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%按钮%' OR body LIKE N'%单击%' OR body LIKE N'%点击%' OR body LIKE N'%button%' OR body LIKE N'%click%' THEN 1 ELSE 0 END)) AS button_word_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%成功%' OR body LIKE N'%success%' THEN 1 ELSE 0 END)) AS success_word_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%失败%' OR body LIKE N'%异常%' OR body LIKE N'%错误%' OR body LIKE N'%fail%' OR body LIKE N'%error%' THEN 1 ELSE 0 END)) AS failure_word_rows,
       SUM(CONVERT(bigint, CASE WHEN body LIKE N'%查询%' OR body LIKE N'%扫描%' OR body LIKE N'%保存%' OR body LIKE N'%过站%' THEN 1 ELSE 0 END)) AS operation_word_rows,
       SUM(CONVERT(bigint, CASE WHEN NULLIF(LTRIM(RTRIM(body)), N'') IS NULL THEN 1 ELSE 0 END)) AS blank_text_rows
FROM events
GROUP BY GROUPING SETS (
    (),
    (EventType, release_candidate),
    (app_label, EventType, release_candidate)
)
ORDER BY dimension DESC, rows_90d DESC, app_label, EventType, release_candidate
OPTION (MAXDOP 1);
