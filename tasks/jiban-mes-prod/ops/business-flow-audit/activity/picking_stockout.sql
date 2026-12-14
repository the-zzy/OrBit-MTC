SELECT COUNT_BIG(CASE WHEN StockOutDatetime >= '20261204' THEN 1 END) AS rows_7d,
       COUNT_BIG(*) AS rows_30d, MAX(StockOutDatetime) AS latest_in_window
FROM dbo.PickingListItemLot
WHERE StockOutDatetime >= '20261111' AND StockOutDatetime < '20261211'
OPTION (MAXDOP 1)
