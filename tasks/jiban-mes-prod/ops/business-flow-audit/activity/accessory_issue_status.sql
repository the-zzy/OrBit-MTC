SELECT COUNT_BIG(*) AS records, MAX(CreateDate) AS latest_created,
       MAX(UploadDate) AS latest_uploaded
FROM dbo.AccessoryIssue
OPTION (MAXDOP 1)
