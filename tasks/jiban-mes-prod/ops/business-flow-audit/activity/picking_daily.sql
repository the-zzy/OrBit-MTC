SELECT CONVERT(date, CreateDate) AS record_day, COUNT_BIG(*) AS created_rows,
       COUNT_BIG(StockOutDatetime) AS with_stockout_timestamp
FROM dbo.PickingListItemLot
WHERE CreateDate >= '20261111' AND CreateDate < '20261211'
GROUP BY CONVERT(date, CreateDate)
ORDER BY record_day
OPTION (MAXDOP 1)
