WITH Target AS (
    SELECT t.object_id, t.name, t.lob_data_space_id
    FROM sys.tables AS t
    WHERE t.schema_id = SCHEMA_ID('dbo')
      AND t.name IN (
        'Workflow', 'WorkflowRoot', 'WorkflowStep', 'WorkflowPath', 'MO', 'SysMetadataFlow',
        'DataChainMove', 'DataChainMove_v2023', 'DataChainMove_210412', 'DataChainStart_v2023',
        'NoStdMove', 'NonStdMove', 'DataChainAdjustmentWarehouse',
        'DCAgeTestEnd', 'DCPackOffLine', 'DCWeightCollect', 'DCFGInStorage', 'DCOffLineScan',
        'DCRepairRecord', 'AIOffLineScan', 'DCSKDUpLineScan', 'RepairUnbind'
      )
), Sizes AS (
    SELECT p.object_id,
           SUM(CASE WHEN p.index_id IN (0, 1) AND a.type = 1 THEN p.rows ELSE 0 END) AS row_estimate,
           SUM(CONVERT(bigint, a.total_pages)) / 128.0 AS reserved_mb_all_indexes
    FROM Target AS t
    INNER JOIN sys.partitions AS p ON p.object_id = t.object_id
    INNER JOIN sys.allocation_units AS a ON a.container_id = CASE WHEN a.type = 2 THEN p.partition_id ELSE p.hobt_id END
    WHERE a.type IN (1, 2, 3)
    GROUP BY p.object_id
)
SELECT t.name AS table_name, s.row_estimate, s.reserved_mb_all_indexes, t.lob_data_space_id,
       HAS_PERMS_BY_NAME(DB_NAME(), 'DATABASE', 'SHOWPLAN') AS has_showplan,
       (
           SELECT i.name, i.is_primary_key, i.type_desc, i.has_filter, i.filter_definition,
                  (
                      SELECT c.name, ic.key_ordinal, ic.is_included_column, ic.is_descending_key
                      FROM sys.index_columns AS ic
                      INNER JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
                      WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id
                      ORDER BY ic.key_ordinal, ic.index_column_id
                      FOR JSON PATH
                  ) AS columns
           FROM sys.indexes AS i
           WHERE i.object_id = t.object_id AND i.index_id > 0 AND i.is_disabled = 0
           ORDER BY i.index_id
           FOR JSON PATH
       ) AS indexes
FROM Target AS t
LEFT JOIN Sizes AS s ON s.object_id = t.object_id
ORDER BY t.name;
