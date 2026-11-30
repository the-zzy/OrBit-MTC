-- 对齐散件栈板：数据库允许 NULL、客户端按空字符串或 0 读取的列。

UPDATE dbo.SysMetadata
SET IsRunObjectScript = 0,
    ScriptImportDll = ''
WHERE RTRIM(MetadataId) = 'MTD1000002F2'
  AND MetadataName = 'KDOrderLoadDiff'
  AND (IsRunObjectScript IS NULL OR ScriptImportDll IS NULL);

UPDATE f
SET AccessCode = N'',
    RegularExpression = N'',
    MustIncludedChar = N''
FROM dbo.SysMetadataField AS f
INNER JOIN dbo.SysMetadataFieldGroup AS g
    ON g.MetadataFieldGroupId = f.MetadataFieldGroupId
WHERE RTRIM(g.MetadataId) = 'MTD1000002F2'
  AND (
        f.AccessCode IS NULL
        OR f.RegularExpression IS NULL
        OR f.MustIncludedChar IS NULL
      );
