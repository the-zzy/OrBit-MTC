SELECT DB_NAME() AS database_name, GETDATE() AS verified_at,
       'PickingListItemLot' AS metric,
       CONVERT(date, CreateDate) AS record_day, COUNT_BIG(*) AS record_count
FROM dbo.PickingListItemLot
WHERE CreateDate >= '20261211' AND CreateDate < '20261214'
GROUP BY CONVERT(date, CreateDate)
UNION ALL
SELECT DB_NAME(), GETDATE(), 'VendorDeliveryRes', CONVERT(date, CreateDate), COUNT_BIG(*)
FROM dbo.VendorDeliveryRes
WHERE CreateDate >= '20261211' AND CreateDate < '20261214'
GROUP BY CONVERT(date, CreateDate)
UNION ALL
SELECT DB_NAME(), GETDATE(), 'AOIUploadData', CONVERT(date, CreateDate), COUNT_BIG(*)
FROM dbo.AOIUploadData
WHERE CreateDate >= '20261211' AND CreateDate < '20261214'
GROUP BY CONVERT(date, CreateDate)
ORDER BY metric, record_day
OPTION (MAXDOP 1)
