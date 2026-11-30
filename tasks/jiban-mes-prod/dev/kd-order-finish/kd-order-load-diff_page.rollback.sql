-- 只删本次新增的配载差异子页。不删 KDYN，不改已有中文（订单号）。

IF OBJECT_ID(N'dbo.KDOrderLoadDiffMainView', N'P') IS NOT NULL
    DROP PROCEDURE dbo.KDOrderLoadDiffMainView;
GO

IF OBJECT_ID(N'dbo.KDOrderLoadDiffTreeView', N'P') IS NOT NULL
    DROP PROCEDURE dbo.KDOrderLoadDiffTreeView;
GO

DECLARE @MtdId CHAR(12) = '';

SET @MtdId = '';
SELECT TOP 1 @MtdId = MetadataId
FROM dbo.SysMetadata
WHERE MetadataName = 'KDOrderLoadDiff'
  AND RTRIM(ParentMetadataId) = 'MTD1000000LI';

IF ISNULL(@MtdId, '') <> ''
BEGIN
    DELETE f
    FROM dbo.SysMetadataField AS f
    INNER JOIN dbo.SysMetadataFieldGroup AS g
        ON g.MetadataFieldGroupId = f.MetadataFieldGroupId
    WHERE RTRIM(g.MetadataId) = RTRIM(@MtdId);

    DELETE FROM dbo.SysMetadataFieldGroup
    WHERE RTRIM(MetadataId) = RTRIM(@MtdId);

    DELETE FROM dbo.SysMetadata
    WHERE RTRIM(MetadataId) = RTRIM(@MtdId);
END

DELETE FROM dbo.SysText
WHERE TextOwner = N'[Public Text]'
  AND TextModule COLLATE Latin1_General_BIN2 IN (
        N'KDOrderLoadDiff',
        N'CkdContainer',
        N'CkdLineQty',
        N'CkdPackQty',
        N'CkdLoadedQty',
        N'CkdDiffQty',
        N'CkdFinish'
    );
GO
