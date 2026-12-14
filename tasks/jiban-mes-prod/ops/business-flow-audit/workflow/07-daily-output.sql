WITH PerWorkOrder AS (
    SELECT d.MOId,
           COUNT_BIG(*) AS positive_rows_90,
           COUNT_BIG(CASE WHEN d.ReportDate >= '20261111' THEN 1 END) AS positive_rows_30,
           MAX(d.ReportDate) AS last_report_date
    FROM dbo.DailyReportDetail AS d
    WHERE d.ReportDate >= '20260912' AND d.ReportDate < '20261211' AND d.OutputQty > 0
    GROUP BY d.MOId
)
SELECT m.WorkflowId AS workflow_id,
       CASE WHEN NULLIF(d.MOId, '') IS NULL THEN 'blank_report_mo'
            WHEN m.MOId IS NULL THEN 'missing_mo'
            WHEN NULLIF(m.WorkflowId, '') IS NULL THEN 'no_workflow_binding'
            ELSE 'has_workflow_binding' END AS mapping_status,
       COUNT_BIG(NULLIF(d.MOId, '')) AS report_mo_keys_90,
       COUNT_BIG(CASE WHEN d.positive_rows_30 > 0 THEN NULLIF(d.MOId, '') END) AS report_mo_keys_30,
       SUM(d.positive_rows_90) AS positive_rows_90,
       SUM(d.positive_rows_30) AS positive_rows_30,
       MAX(d.last_report_date) AS last_report_date_in_window
FROM PerWorkOrder AS d
LEFT JOIN dbo.MO AS m ON m.MOId = CONVERT(char(12), d.MOId) AND LEN(d.MOId) = 12
GROUP BY m.WorkflowId,
       CASE WHEN NULLIF(d.MOId, '') IS NULL THEN 'blank_report_mo'
            WHEN m.MOId IS NULL THEN 'missing_mo'
            WHEN NULLIF(m.WorkflowId, '') IS NULL THEN 'no_workflow_binding'
            ELSE 'has_workflow_binding' END
ORDER BY positive_rows_90 DESC, m.WorkflowId
OPTION (MAXDOP 1);
