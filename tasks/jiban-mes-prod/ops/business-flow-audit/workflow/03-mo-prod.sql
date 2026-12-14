SELECT m.WorkflowId AS workflow_id,
       COUNT_BIG(*) AS orders_90,
       COUNT_BIG(CASE WHEN m.CreateDate >= '20261111' THEN 1 END) AS orders_30,
       COUNT_BIG(CASE WHEN m.MOQtyDone > 0 THEN 1 END) AS orders_90_qty_done_positive,
       COUNT_BIG(CASE WHEN m.CreateDate >= '20261111' AND m.MOQtyDone > 0 THEN 1 END) AS orders_30_qty_done_positive,
       MAX(m.CreateDate) AS last_order_created_in_window
FROM dbo.MO AS m WITH (INDEX(IX_MO_CreateDate), FORCESEEK)
WHERE m.CreateDate >= '20260912' AND m.CreateDate < '20261211'
GROUP BY m.WorkflowId
ORDER BY orders_90 DESC, m.WorkflowId
OPTION (MAXDOP 1);
