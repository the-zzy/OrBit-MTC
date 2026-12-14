WITH PerStep AS (
    SELECT x.WorkflowStepId, COUNT_BIG(*) AS scan_rows,
           MAX(x.CreateDate) AS last_scan_in_window
    FROM dbo.DCSKDUpLineScan AS x WITH (INDEX(IX_DCSKDUpLineScan_CreateDate), FORCESEEK)
    WHERE x.CreateDate >= '20261210' AND x.CreateDate < '20261211'
    GROUP BY x.WorkflowStepId
)
SELECT s.WorkflowId AS workflow_id,
       SUM(x.scan_rows) AS scan_rows,
       MAX(x.last_scan_in_window) AS last_scan_in_window
FROM PerStep AS x
LEFT JOIN dbo.WorkflowStep AS s ON s.WorkflowStepId = x.WorkflowStepId
GROUP BY s.WorkflowId
ORDER BY scan_rows DESC, s.WorkflowId
OPTION (MAXDOP 1);
