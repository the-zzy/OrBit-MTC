-- =============================================
-- Description:	SKD 成品订单查询报表 —— 回滚（zongzhuang-mes-prod）
-- Remark:		按本次发布实际生成的主键精确删除。
-- =============================================
IF OBJECT_ID(N'dbo.Query_SKDOrderQueryDoMethod', N'P') IS NOT NULL
    DROP PROCEDURE dbo.Query_SKDOrderQueryDoMethod;
GO

DELETE FROM dbo.SysMenu WHERE MenuId = 'SMU10000066J';
DELETE FROM dbo.SysText WHERE SysTextId IN ('STX10000BA6T', 'STX10000BA6U', 'STX10000BA6V', 'STX10000BA6W');
DELETE FROM dbo.SysMetadataMethod WHERE MetadataMethodId = 'SMM1000003B9';
DELETE FROM dbo.SysMetadataQuery WHERE MetadataQueryId IN ('SMQ1000001YA', 'SMQ1000001YB', 'SMQ1000001YC', 'SMQ1000001YD');
DELETE FROM dbo.SysMetadataFieldGroup WHERE MetadataFieldGroupId = 'MFG1000002ZW';
DELETE FROM dbo.SysMetadata WHERE MetadataId = 'MTD1000002H3';
DELETE FROM dbo.SysPlugIn WHERE PluginId = 'SPI10000035M';
GO

SELECT '回滚后核对' AS Kind,
       (SELECT COUNT(*) FROM dbo.SysPlugIn WHERE PluginId = 'SPI10000035M') AS PluginCnt,
       (SELECT COUNT(*) FROM dbo.SysMetadata WHERE MetadataId = 'MTD1000002H3') AS MetaCnt,
       (SELECT COUNT(*) FROM dbo.SysMetadataFieldGroup WHERE MetadataFieldGroupId = 'MFG1000002ZW') AS GroupCnt,
       (SELECT COUNT(*) FROM dbo.SysMetadataQuery WHERE MetadataQueryId IN ('SMQ1000001YA','SMQ1000001YB','SMQ1000001YC','SMQ1000001YD')) AS QueryCnt,
       (SELECT COUNT(*) FROM dbo.SysMetadataMethod WHERE MetadataMethodId = 'SMM1000003B9') AS MethodCnt,
       (SELECT COUNT(*) FROM dbo.SysMenu WHERE MenuId = 'SMU10000066J') AS MenuCnt,
       (SELECT COUNT(*) FROM dbo.SysText WHERE SysTextId IN ('STX10000BA6T','STX10000BA6U','STX10000BA6V','STX10000BA6W')) AS TextCnt,
       CASE WHEN OBJECT_ID(N'dbo.Query_SKDOrderQueryDoMethod', N'P') IS NULL THEN 0 ELSE 1 END AS ProcCnt;
GO
