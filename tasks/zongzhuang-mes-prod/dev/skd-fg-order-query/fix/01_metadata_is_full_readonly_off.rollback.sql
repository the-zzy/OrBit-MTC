-- 回滚：IsFullReadOnly 恢复为 1
UPDATE dbo.SysMetadata
SET    IsFullReadOnly = 1
WHERE  MetadataId = 'MTD1000002H3';
GO
