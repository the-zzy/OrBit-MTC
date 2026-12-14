WITH Evidence AS (
    SELECT 'aging_end' AS source_key, a.WorkflowId, a.CreateDate
    FROM dbo.DCAgeTestEnd AS a
    WHERE a.CreateDate >= '20260912' AND a.CreateDate < '20261211' AND ISNULL(a.IsCancel, 0) = 0
    UNION ALL
    SELECT 'weighing', a.WorkflowId, a.CreateDate
    FROM dbo.DCWeightCollect AS a WITH (INDEX(IX_CreateDate), FORCESEEK)
    WHERE a.CreateDate >= '20260912' AND a.CreateDate < '20261211'
    UNION ALL
    SELECT 'pack_offline', a.WorkflowId, a.CreateDate
    FROM dbo.DCPackOffLine AS a
    WHERE a.CreateDate >= '20260912' AND a.CreateDate < '20261211'
    UNION ALL
    SELECT 'fg_putaway', a.WorkflowId, a.CreateDate
    FROM dbo.DCFGInStorage AS a
    WHERE a.CreateDate >= '20260912' AND a.CreateDate < '20261211' AND ISNULL(a.IsCancel, 0) = 0
)
SELECT source_key, WorkflowId AS workflow_id,
       COUNT_BIG(*) AS events_90,
       COUNT_BIG(CASE WHEN CreateDate >= '20261111' THEN 1 END) AS events_30,
       MAX(CreateDate) AS last_event_in_window
FROM Evidence
GROUP BY source_key, WorkflowId
ORDER BY source_key, events_90 DESC, WorkflowId
OPTION (MAXDOP 1);
