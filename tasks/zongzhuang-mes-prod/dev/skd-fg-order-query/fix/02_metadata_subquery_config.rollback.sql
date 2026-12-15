-- 回滚：关闭子查询配置
UPDATE dbo.SysMetadataMethod
SET    IsRunSubQuery = 0,
       SubQuerySQLMethod = N'',
       SubQueryParameter = N''
WHERE  MetadataMethodId = 'SMM1000003B9';
GO
