SELECT DB_NAME() AS database_name, GETDATE() AS server_time, t.name AS table_name,
       i.name AS index_name, p.table_rows,
       c.name AS leading_column
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.indexes i ON i.object_id = t.object_id AND i.is_disabled = 0
LEFT JOIN sys.index_columns k ON k.object_id = i.object_id AND k.index_id = i.index_id AND k.key_ordinal = 1
LEFT JOIN sys.columns c ON c.object_id = k.object_id AND c.column_id = k.column_id
JOIN (SELECT object_id, SUM(rows) AS table_rows FROM sys.partitions WHERE index_id IN (0, 1) GROUP BY object_id) p
     ON p.object_id = t.object_id
WHERE s.name = 'dbo'
  AND t.name IN ('AccessoryStir','AccessoryOutRefrigerator','AccessoryGetUse','AccessoryIssue',
                 'AgingCabinetLoadMaintLog','PcbSideCheck','AOIUploadData','DCBotMinScan','WorkflowDefect',
                 'VendorDeliveryRes','PickingListItemLot')
ORDER BY t.name, i.index_id
