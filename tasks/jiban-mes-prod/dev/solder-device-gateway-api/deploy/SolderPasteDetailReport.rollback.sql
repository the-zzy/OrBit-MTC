-- ============================================================
-- 锡膏流转明细报表 回滚脚本
-- 库：jiban-mes-prod（基板正式）
-- 删除：插件 AYSD、按钮、查询条件、字段组、元对象、取数过程
-- 由人工执行（表删除需人工在客户端跑）
-- ============================================================

DELETE FROM dbo.SysPlugIn
WHERE PluginCommand = N'AYSD';

DELETE FROM dbo.SysMetadataMethod
WHERE MetadataFieldGroupId = (SELECT MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId =
        (SELECT MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery'));

DELETE FROM dbo.SysMetadataQuery
WHERE MetadataFieldGroupId = (SELECT MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId =
        (SELECT MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery'));

DELETE FROM dbo.SysMetadataFieldGroup
WHERE MetadataId = (SELECT MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery');

DELETE FROM dbo.SysMetadata
WHERE MetadataName = N'SolderPasteDetailQuery';

-- 取数过程
IF OBJECT_ID(N'dbo.SolderPasteDetailQueryDoMethod', N'P') IS NOT NULL
    DROP PROCEDURE dbo.SolderPasteDetailQueryDoMethod;

PRINT N'锡膏流转明细报表已回滚';
