SELECT r.DefectWorkflowId AS workflow_id,
       COUNT_BIG(*) AS records_90,
       COUNT_BIG(CASE WHEN r.CreateDate >= '20261111' THEN 1 END) AS records_30,
       MAX(r.CreateDate) AS last_record_in_window
FROM dbo.DCRepairRecord AS r WITH (INDEX(IX_DCRepairRecord_CreateDate), FORCESEEK)
WHERE r.CreateDate >= '20260912' AND r.CreateDate < '20261211'
  AND ISNULL(r.IsCancel, 0) = 0
GROUP BY r.DefectWorkflowId
ORDER BY records_90 DESC, r.DefectWorkflowId
OPTION (MAXDOP 1);
