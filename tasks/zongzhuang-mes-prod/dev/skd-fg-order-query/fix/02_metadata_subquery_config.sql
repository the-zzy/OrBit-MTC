-- =============================================
-- Description:	SKD成品订单查询 —— 查询表单配置子查询
-- Remark:		SysMetadataMethod（SMM1000003B9）启用子查询：
--              SubQuerySQLMethod = Query_SKDOrderSubQueryDoMethod
--              SubQueryParameter = SKDOrderInfoId（主查询结果列）
-- =============================================
UPDATE dbo.SysMetadataMethod
SET    IsRunSubQuery = 1,
       SubQuerySQLMethod = N'Query_SKDOrderSubQueryDoMethod',
       SubQueryParameter = N'SKDOrderInfoId'
WHERE  MetadataMethodId = 'SMM1000003B9';

SELECT MetadataMethodId, MethodName, SQLDoMethod, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter
FROM dbo.SysMetadataMethod
WHERE MetadataMethodId = 'SMM1000003B9';
GO
