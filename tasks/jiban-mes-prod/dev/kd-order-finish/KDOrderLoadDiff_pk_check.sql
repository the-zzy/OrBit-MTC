DECLARE @id CHAR(12) = dbo.Fn_GetObjectPKId(12, N'KDOrderLoadDiff', NEXT VALUE FOR dbo.KDOrderLoadDiff_PK);

IF LEN(RTRIM(@id)) <> 12 OR LEFT(@id, 4) <> 'KDLD'
BEGIN
    RAISERROR(N'主键格式不对', 16, 1);
    RETURN;
END

INSERT INTO dbo.KDOrderLoadDiff (KDOrderLoadDiffId)
VALUES (@id);

DELETE FROM dbo.KDOrderLoadDiff
WHERE KDOrderLoadDiffId = @id;

IF EXISTS (SELECT 1 FROM dbo.KDOrderLoadDiff WHERE KDOrderLoadDiffId = @id)
BEGIN
    RAISERROR(N'测试行没有删掉', 16, 1);
END
