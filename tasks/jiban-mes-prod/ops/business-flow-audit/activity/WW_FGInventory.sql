SELECT DB_NAME() AS database_name,
       COUNT_BIG(CASE WHEN [OutDate] >= '20261204' THEN 1 END) AS rows_7d,
       COUNT_BIG(CASE WHEN [OutDate] >= '20261111' THEN 1 END) AS rows_30d,
       COUNT_BIG(*) AS rows_90d,
       MAX([OutDate]) AS latest_in_window
FROM dbo.[WW_FGInventory]
WHERE [OutDate] >= '20260912' AND [OutDate] < '20261211'
OPTION (MAXDOP 1)
