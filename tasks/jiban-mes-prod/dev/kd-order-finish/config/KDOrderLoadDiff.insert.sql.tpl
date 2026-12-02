-- 散件订单（KDOrderInfo / MTD1000000LI）子页「配载差异」。不新建插件。
-- 列表入参 @I_ParentPKId = 散件订单 KDOrderInfoId。
-- 不写 MainSave / MainDelete。行主键沿用 KDBoxItem（SOB10000014M）。
-- ID 占位符由 config/gen_config.py 按目标库替换。本文件不能直接执行。

DECLARE @MtdId CHAR(12) = '';
DECLARE @GrpId CHAR(12) = '';

SET @MtdId = '';
SELECT TOP 1 @MtdId = MetadataId
FROM dbo.SysMetadata
WHERE MetadataName = 'KDOrderLoadDiff';

IF ISNULL(@MtdId, '') = ''
BEGIN
    SET @MtdId = '{{MTD_ID}}';
    INSERT INTO dbo.SysMetadata
        (MetadataId, MetadataName, MetadataDescription, MetadataMajorVersion, MetadataMinorVersion,
         IsActivity, IsFullReadOnly, IsTreeViewStyle, IsMultiPageSupport, ObjectId,
         TreeView, SubTreeView, MainView, MainSave, MainDelete, FilterField, Sequence,
         IsEnterKeySupport, IsShowModifyHistory, IsMergeSameCell, TreeViewMargedField,
         ParentMetadataId, Protected, TreeWidth, TreeColumnCount, TreeViewColorControl,
         CreateDate, IsHidden, IsRunObjectScript, ObjectScript, ScriptImportDll, MainViewKanbanId)
    VALUES
        (@MtdId, 'KDOrderLoadDiff', N'配载差异', '10', 1,
         1, 0, 1, 0, 'SOB10000014M',
         'KDOrderLoadDiffTreeView', '', 'KDOrderLoadDiffMainView', '', '', NULL, '96',
         1, 1, 0, '', 'MTD1000000LI', 0, 120, 1, '',
         GETDATE(), 0, 0, NULL, '', NULL);
END

SET @GrpId = '';
SELECT TOP 1 @GrpId = MetadataFieldGroupId
FROM dbo.SysMetadataFieldGroup
WHERE RTRIM(MetadataId) = RTRIM(@MtdId)
  AND FieldGroupName = N'配载差异';

IF ISNULL(@GrpId, '') = ''
BEGIN
    SET @GrpId = '{{MFG_ID}}';
    INSERT INTO dbo.SysMetadataFieldGroup
        (MetadataFieldGroupId, MetadataId, FieldGroupSequence, IsActivity, FieldGroupName,
         FieldGroupHeight, ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected,
         IsHidden, AccessCode, CreateDate)
    VALUES
        (@GrpId, @MtdId, '01', 1, N'配载差异',
         500, 3, 200, 20, 0, 0,
         0, '', GETDATE());
END

IF OBJECT_ID(N'tempdb..#DiffField') IS NOT NULL DROP TABLE #DiffField;

CREATE TABLE #DiffField
(
    Id        CHAR(12) NOT NULL,
    FieldName NVARCHAR(100) NOT NULL,
    IsHidden  BIT NOT NULL,
    Decimals  VARCHAR(4) NOT NULL
);

INSERT INTO #DiffField (Id, FieldName, IsHidden, Decimals)
VALUES
    ('{{MDF_ID1}}', N'KDBoxItemId', 1, '0.0'),
    ('{{MDF_ID2}}', N'OrderName', 0, '0.0'),
    ('{{MDF_ID3}}', N'CkdContainer', 0, '0.0'),
    ('{{MDF_ID4}}', N'CkdLineQty', 0, '0.00'),
    ('{{MDF_ID5}}', N'CkdPackQty', 0, '0.00'),
    ('{{MDF_ID6}}', N'CkdLoadedQty', 0, '0.00'),
    ('{{MDF_ID7}}', N'CkdDiffQty', 0, '0.00'),
    ('{{MDF_ID8}}', N'CkdFinish', 0, '0.0');

DECLARE @n INT = 1;
DECLARE @nMax INT = (SELECT COUNT(*) FROM #DiffField);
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

    SELECT @FieldId = Id,
           @FieldName = FieldName,
           @IsHidden = IsHidden,
           @Decimals = Decimals
    FROM #DiffField
    ORDER BY Id
    OFFSET (@n - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.SysMetadataField
        WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId)
          AND FieldName = @FieldName COLLATE Latin1_General_BIN2
    )
    BEGIN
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

DROP TABLE #DiffField;

IF OBJECT_ID(N'tempdb..#DiffText') IS NOT NULL DROP TABLE #DiffText;

CREATE TABLE #DiffText
(
    Id         CHAR(12) NOT NULL,
    TextModule NVARCHAR(100) NOT NULL,
    Text2      NVARCHAR(400) NOT NULL
);

INSERT INTO #DiffText (Id, TextModule, Text2)
VALUES
    ('{{STX_ID1}}', N'KDOrderLoadDiff', N'配载差异'),
    ('{{STX_ID2}}', N'CkdContainer', N'货柜'),
    ('{{STX_ID3}}', N'CkdLineQty', N'本行配载'),
    ('{{STX_ID4}}', N'CkdPackQty', N'包装数'),
    ('{{STX_ID5}}', N'CkdLoadedQty', N'配载数'),
    ('{{STX_ID6}}', N'CkdDiffQty', N'差异'),
    ('{{STX_ID7}}', N'CkdFinish', N'完成状态');

DECLARE @t INT = 1;
DECLARE @tMax INT = (SELECT COUNT(*) FROM #DiffText);
DECLARE @TextId CHAR(12) = '';
DECLARE @TextModule NVARCHAR(100) = N'';
DECLARE @Text2 NVARCHAR(400) = N'';
DECLARE @ExistsId CHAR(12) = '';

WHILE @t <= @tMax
BEGIN
    SET @TextId = '';
    SET @TextModule = N'';
    SET @Text2 = N'';
    SET @ExistsId = '';

    SELECT @TextId = Id,
           @TextModule = TextModule,
           @Text2 = Text2
    FROM #DiffText
    ORDER BY Id
    OFFSET (@t - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    SELECT TOP 1 @ExistsId = SysTextId
    FROM dbo.SysText
    WHERE TextOwner = N'[Public Text]'
      AND TextModule = @TextModule COLLATE Latin1_General_BIN2;

    IF ISNULL(@ExistsId, '') = ''
    BEGIN
        INSERT INTO dbo.SysText
            (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
        VALUES
            (@TextId, N'[Public Text]', @TextModule, '', @TextModule, @Text2, GETDATE());
    END

    SET @t = @t + 1;
END

DROP TABLE #DiffText;
GO
