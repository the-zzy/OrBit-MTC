SELECT f.WorkflowId AS workflow_id,
       COUNT_BIG(*) AS step_starts_90,
       COUNT_BIG(CASE WHEN f.StartTime >= '20261111' THEN 1 END) AS step_starts_30,
       COUNT_BIG(CASE WHEN f.EndTime >= '20260912' AND f.EndTime < '20261211' THEN 1 END)
           AS same_cohort_step_ends_90,
       MAX(f.StartTime) AS last_start_in_window
FROM dbo.SysMetadataFlow AS f
WHERE f.StartTime >= '20260912' AND f.StartTime < '20261211'
GROUP BY f.WorkflowId
ORDER BY step_starts_90 DESC, f.WorkflowId
OPTION (MAXDOP 1);
