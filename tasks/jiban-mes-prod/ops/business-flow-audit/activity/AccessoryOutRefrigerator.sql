SELECT DB_NAME() AS database_name,
       COUNT_BIG(CASE WHEN [CreateDate] >= '20261204' THEN 1 END) AS rows_7d,
       COUNT_BIG(CASE WHEN [CreateDate] >= '20261111' THEN 1 END) AS rows_30d,
       COUNT_BIG(*) AS rows_90d,
       MAX([CreateDate]) AS latest_in_window
FROM dbo.[AccessoryOutRefrigerator]
WHERE [CreateDate] >= '20260912' AND [CreateDate] < '20261211'
OPTION (MAXDOP 1)
