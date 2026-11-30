-- 用表对象按钮同一过程重建配载差异元对象。
-- 先登记表对象，删掉原先直接插入的元对象，再执行 SysObjectDoMethod。
-- 元字段按表列用 SysGetObjectPKId 取号。当前 SysObjectDoMethod 不插 SysMetadataField。
-- SysText_PK 已单独拨到 618999，跳过先前 gen_config 占用的 STX10000D9M8～D9ME。

DECLARE @ObjectId CHAR(12) = '';
DECLARE @ReturnMessage NVARCHAR(MAX) = N'';
DECLARE @IsNewRow BIT = 0;
DECLARE @ExceptionFieldName NVARCHAR(100) = N'';
DECLARE @Ret INT = 0;
DECLARE @MtdId CHAR(12) = '';
DECLARE @GrpId CHAR(12) = '';

IF NOT EXISTS (SELECT 1 FROM dbo.SysObject WHERE ObjectName = N'KDOrderLoadDiff')
BEGIN
    SET @ObjectId = '';
    EXEC dbo.SysGetObjectPKId
        @ObjectId = '',
        @ObjectName = N'SysObject',
        @PKID = @ObjectId OUTPUT;

    EXEC @Ret = dbo.SysObjectSaveData
        @I_ReturnMessage = @ReturnMessage OUTPUT,
        @I_IsNewRow = @IsNewRow OUTPUT,
        @I_ExceptionFieldName = @ExceptionFieldName OUTPUT,
        @I_PKId = @ObjectId,
        @ObjectName = N'KDOrderLoadDiff',
        @ObjectDescription = N'配载差异',
        @ObjectType = N'O',
        @ObjectRev = N'10.00',
        @ObjectPKHeader = 'KDLD',
        @ObjectPKCounter = 0;

    IF @Ret <> 0
    BEGIN
        RAISERROR(@ReturnMessage, 16, 1);
        RETURN;
    END
END

SET @MtdId = '';
SELECT TOP 1 @MtdId = MetadataId
FROM dbo.SysMetadata
WHERE MetadataName = 'KDOrderLoadDiff';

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

SET @ReturnMessage = N'';
EXEC dbo.SysObjectDoMethod
    @I_Sender = N'Auto Create Metaobject',
    @I_ReturnMessage = @ReturnMessage OUTPUT,
    @ObjectName = N'KDOrderLoadDiff';

SET @MtdId = '';
SELECT TOP 1 @MtdId = MetadataId
FROM dbo.SysMetadata
WHERE MetadataName = 'KDOrderLoadDiff';

IF ISNULL(@MtdId, '') = ''
BEGIN
    RAISERROR(N'Auto Create Metaobject 没有生成 KDOrderLoadDiff', 16, 1);
    RETURN;
END

UPDATE dbo.SysMetadata
SET ParentMetadataId = 'MTD1000000LI',
    Sequence = '6',
    IsActivity = 1,
    IsHidden = 0,
    IsFullReadOnly = 0,
    IsTreeViewStyle = 1,
    IsEnterKeySupport = 1,
    IsShowModifyHistory = 1,
    IsMergeSameCell = 0,
    Protected = 0,
    TreeWidth = 120,
    TreeColumnCount = 1,
    SubTreeView = '',
    TreeViewMargedField = '',
    TreeViewColorControl = '',
    MainSave = '',
    MainDelete = '',
    IsRunObjectScript = 0,
    ScriptImportDll = '',
    MetadataDescription = N'配载差异'
WHERE RTRIM(MetadataId) = RTRIM(@MtdId);

SET @GrpId = '';
SELECT TOP 1 @GrpId = MetadataFieldGroupId
FROM dbo.SysMetadataFieldGroup
WHERE RTRIM(MetadataId) = RTRIM(@MtdId)
  AND FieldGroupName = N'KDOrderLoadDiff Default Group';

IF ISNULL(@GrpId, '') = ''
BEGIN
    RAISERROR(N'没有生成 KDOrderLoadDiff Default Group', 16, 1);
    RETURN;
END

IF OBJECT_ID(N'tempdb..#Col') IS NOT NULL DROP TABLE #Col;
CREATE TABLE #Col
(
    FieldName NVARCHAR(100) NOT NULL,
    IsHidden BIT NOT NULL,
    Decimals VARCHAR(4) NOT NULL,
    SortNo INT NOT NULL
);

INSERT INTO #Col (FieldName, IsHidden, Decimals, SortNo)
VALUES
    (N'KDOrderLoadDiffId', 1, '0.0', 1),
    (N'OrderName', 0, '0.0', 2),
    (N'CkdContainer', 0, '0.0', 3),
    (N'CkdLineQty', 0, '0.00', 4),
    (N'CkdPackQty', 0, '0.00', 5),
    (N'CkdLoadedQty', 0, '0.00', 6),
    (N'CkdDiffQty', 0, '0.00', 7),
    (N'CkdFinish', 0, '0.0', 8),
    (N'KDOrderInfoId', 1, '0.0', 9),
    (N'CreateDate', 1, '0.0', 10),
    (N'ModifyDate', 1, '0.0', 11),
    (N'IsCancel', 1, '0.0', 12);

DECLARE @n INT = 1;
DECLARE @nMax INT = 12;
DECLARE @FieldId CHAR(12) = '';
DECLARE @FieldName NVARCHAR(100) = N'';
DECLARE @IsHidden BIT = 0;
DECLARE @Decimals VARCHAR(4) = '';

WHILE @n <= @nMax
BEGIN
    SET @FieldId = '';
    SET @FieldName = N'';
    SET @IsHidden = 0;
    SET @Decimals = '';

    SELECT @FieldName = FieldName,
           @IsHidden = IsHidden,
           @Decimals = Decimals
    FROM #Col
    WHERE SortNo = @n;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.SysMetadataField
        WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId)
          AND FieldName = @FieldName COLLATE Latin1_General_BIN2
    )
    BEGIN
        EXEC dbo.SysGetObjectPKId
            @ObjectId = '',
            @ObjectName = N'SysMetadataField',
            @PKID = @FieldId OUTPUT;

        INSERT INTO dbo.SysMetadataField
            (MetadataFieldId, MetadataFieldGroupId, FieldName, IsValueListUsage, ControlLine,
             ValueList, ValueListFilterField, IsReadOnly, IsHidden, IsMustInput,
             DecimalDefine, AccessCode, RegularExpression, MustIncludedChar, Protected, CreateDate)
        VALUES
            (@FieldId, @GrpId, @FieldName, 0, 0,
             N'', N'', 1, @IsHidden, 0,
             @Decimals, N'', N'', N'', 0, GETDATE());
    END

    SET @n = @n + 1;
END

DROP TABLE #Col;

UPDATE dbo.SysText
SET Text2 = N'配载差异'
WHERE TextOwner = N'[Public Text]'
  AND TextModule = N'KDOrderLoadDiff' COLLATE Latin1_General_BIN2
  AND ISNULL(Text2, N'') = N'';
