SELECT t.name AS table_name, p.table_rows, i.name AS index_name, c.name AS leading_column
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.indexes i ON i.object_id = t.object_id AND i.is_disabled = 0
LEFT JOIN sys.index_columns k ON k.object_id = i.object_id AND k.index_id = i.index_id AND k.key_ordinal = 1
LEFT JOIN sys.columns c ON c.object_id = k.object_id AND c.column_id = k.column_id
JOIN (SELECT object_id, SUM(rows) AS table_rows FROM sys.partitions WHERE index_id IN (0, 1) GROUP BY object_id) p
     ON p.object_id = t.object_id
WHERE s.name = 'dbo'
  AND t.name IN ('ShipPallet', 'ShipBox', 'OQACheckItem', 'PredictInStorage', 'DIPFGLotQCConfirm',
                 'DIPFGLotLog', 'CKDPackingBox', 'DeliveryOrder', 'DataChainInStorage', 'WW_FGInventory')
ORDER BY t.name, i.index_id
