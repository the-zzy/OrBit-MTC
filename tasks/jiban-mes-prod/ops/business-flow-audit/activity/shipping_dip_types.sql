SELECT 'DIPFGLotLog' AS table_name, CONVERT(nvarchar(50), Direction) AS event_kind,
       COUNT_BIG(CASE WHEN CreateDate >= '20261204' THEN 1 END) AS rows_7d,
       COUNT_BIG(CASE WHEN CreateDate >= '20261111' THEN 1 END) AS rows_30d,
       COUNT_BIG(*) AS rows_90d
FROM dbo.DIPFGLotLog
WHERE CreateDate >= '20260912' AND CreateDate < '20261211'
GROUP BY Direction
UNION ALL
SELECT 'DIPFGLotQCConfirm', CONVERT(nvarchar(50), ConfirmResult),
       COUNT_BIG(CASE WHEN CreateDate >= '20261204' THEN 1 END),
       COUNT_BIG(CASE WHEN CreateDate >= '20261111' THEN 1 END),
       COUNT_BIG(*)
FROM dbo.DIPFGLotQCConfirm
WHERE CreateDate >= '20260912' AND CreateDate < '20261211'
GROUP BY ConfirmResult
ORDER BY table_name, event_kind
OPTION (MAXDOP 1)
