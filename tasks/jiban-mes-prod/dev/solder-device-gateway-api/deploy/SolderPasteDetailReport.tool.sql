-- 由 scripts/query_metadata_tool.py 生成，勿手改
-- 目标库：jiban-mes-prod
-- 元对象：SolderPasteDetailQuery    插件命令：AYSD

DECLARE @MtdId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadata', 500001);
DECLARE @MfgId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataFieldGroup', 500001);
DECLARE @SmmId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataMethod', 500001);
DECLARE @PluginId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysPlugIn', 500001);
DECLARE @SsqId CHAR(12) = '';

-- 元对象已存在就复用原主键
IF EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery')
    SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery';
IF EXISTS (SELECT 1 FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId)
    SELECT TOP 1 @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId;
IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE MetadataId = @MtdId)
    SELECT TOP 1 @PluginId = PluginId FROM dbo.SysPlugIn WHERE MetadataId = @MtdId;
IF EXISTS (SELECT 1 FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = N'SolderPasteDetailQueryDoMethod')
    SELECT TOP 1 @SmmId = MetadataMethodId FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = N'SolderPasteDetailQueryDoMethod';

-- 1. 元对象
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery')
BEGIN
    INSERT INTO dbo.SysMetadata
        ( MetadataId, ObjectId, MetadataName, MetadataDescription, MetadataMajorVersion, MetadataMinorVersion,
          IsActivity, IsFullReadOnly, IsTreeViewStyle, IsMultiPageSupport, TreeView, SubTreeView, MainView,
          MainSave, MainDelete, FilterField, Sequence, IsEnterKeySupport, IsShowModifyHistory, IsMergeSameCell,
          TreeViewMargedField, ParentMetadataId, Protected, TreeWidth, TreeColumnCount, TreeViewColorControl,
          CreateDate, IsHidden, IsRunObjectScript, MainViewKanbanId )
    VALUES
        ( @MtdId, N'SOB10000016G', N'SolderPasteDetailQuery', N'锡膏流转明细',
          '10', 1, 1, 1,
          1, 0, N'', N'', N'', N'', N'',
          NULL, N'', 1, 1, 0,
          N'', N'            ', 0, 120, 1,
          N'', GETDATE(), 0, NULL, N'' );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadata
    SET MetadataDescription = N'锡膏流转明细', ObjectId = N'SOB10000016G', IsFullReadOnly = 1, IsTreeViewStyle = 1,
        TreeWidth = 120, TreeColumnCount = 1, IsActivity = 1
    WHERE MetadataName = N'SolderPasteDetailQuery';
    SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery';
END;

-- 2. 字段组（页签）
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId)
BEGIN
    INSERT INTO dbo.SysMetadataFieldGroup
        ( MetadataFieldGroupId, MetadataId, FieldGroupName, FieldGroupSequence, IsActivity, FieldGroupHeight,
          ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected, IsHidden, AccessCode, CreateDate )
    VALUES
        ( @MfgId, @MtdId, N'SolderPasteDetail Default Group', N'01', 1, 320, 1, 200, 20, 0, 0, 0, N'', GETDATE() );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadataFieldGroup
    SET FieldGroupName = N'SolderPasteDetail Default Group', FieldGroupSequence = N'01', FieldGroupHeight = 320, ColumnCount = 1, IsActivity = 1
    WHERE MetadataId = @MtdId;
    SELECT TOP 1 @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId;
END;

-- 3. 查询条件（按 FieldName 幂等）
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'AccessoryBarcodeScan')
BEGIN
    INSERT INTO dbo.SysMetadataQuery
        ( MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
          IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden )
    VALUES
        ( dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500006), @MfgId, N'AccessoryBarcodeScan', N'C', N'01', N'', 0, NULL, N'', 0, 0 );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadataQuery
    SET DataType = N'C', FieldSequence = N'01', IsValueListUsage = 0, ValueList = N'', IsHidden = 0
    WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'AccessoryBarcodeScan';
END;
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'ProductName')
BEGIN
    INSERT INTO dbo.SysMetadataQuery
        ( MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
          IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden )
    VALUES
        ( dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500007), @MfgId, N'ProductName', N'C', N'02', N'', 0, NULL, N'', 0, 0 );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadataQuery
    SET DataType = N'C', FieldSequence = N'02', IsValueListUsage = 0, ValueList = N'', IsHidden = 0
    WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'ProductName';
END;
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'WorkcenterName')
BEGIN
    INSERT INTO dbo.SysMetadataQuery
        ( MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
          IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden )
    VALUES
        ( dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500008), @MfgId, N'WorkcenterName', N'C', N'03', N'', 1, NULL, N'WorkcenterSMT_ViewList', 0, 0 );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadataQuery
    SET DataType = N'C', FieldSequence = N'03', IsValueListUsage = 1, ValueList = N'WorkcenterSMT_ViewList', IsHidden = 0
    WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'WorkcenterName';
END;
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateFrom')
BEGIN
    INSERT INTO dbo.SysMetadataQuery
        ( MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
          IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden )
    VALUES
        ( dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500009), @MfgId, N'DateFrom', N'D', N'04', N'', 0, NULL, N'', 0, 0 );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadataQuery
    SET DataType = N'D', FieldSequence = N'04', IsValueListUsage = 0, ValueList = N'', IsHidden = 0
    WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateFrom';
END;
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateTo')
BEGIN
    INSERT INTO dbo.SysMetadataQuery
        ( MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
          IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden )
    VALUES
        ( dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500010), @MfgId, N'DateTo', N'D', N'05', N'', 0, NULL, N'', 0, 0 );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadataQuery
    SET DataType = N'D', FieldSequence = N'05', IsValueListUsage = 0, ValueList = N'', IsHidden = 0
    WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateTo';
END;

-- 4. 按钮（查询条件按 MainViewParameter 传给取数过程）
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = N'SolderPasteDetailQueryDoMethod')
BEGIN
    INSERT INTO dbo.SysMetadataMethod
        ( MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod, IsBeforeRunningConfirm,
          PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView, DefaultChart, MainViewParameter, AccessCode,
          DialogParameter, Protected, IsAutoRunQuery, QueryMargedField, QuerySummaryField, QueryColorControl,
          IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter, SubQueryColorControl, IsPrintMethod,
          IsPreview, LabelLeftMargin, LabelTopMargin, LabelFileSP, LabelFileName, IsWriteToPort, IsShowDataSetWindow,
          PortNumber, CreateDate, IsRunWithSub, UDialogParameter )
    VALUES
        ( @SmmId, @MfgId, N'01', N'Refresh', N'SolderPasteDetailQueryDoMethod', 0, N'', 1, 0, N'', N'AccessoryBarcodeScan,ProductName,WorkcenterName,DateFrom,DateTo', N'', N'', 0,
          1, N'', N'', N'', 1, 0, N'', N'', N'', 0, 1, 0, 0, N'', N'', 0, 0, N'LPT1:', GETDATE(), 0, N'' );
END
ELSE
BEGIN
    UPDATE dbo.SysMetadataMethod
    SET MainViewParameter = N'AccessoryBarcodeScan,ProductName,WorkcenterName,DateFrom,DateTo', IsAcceptMainViewAsParameter = 1, IsAutoRunQuery = 1, IsPreview = 1,
        MethodName = N'Refresh', MethodSequence = N'01'
    WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = N'SolderPasteDetailQueryDoMethod';
    SELECT TOP 1 @SmmId = MetadataMethodId FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = N'SolderPasteDetailQueryDoMethod';
END;

-- 5. 插件
IF NOT EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE PluginCommand = N'AYSD')
BEGIN
    INSERT INTO dbo.SysPlugIn
        ( PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName, PluginImageURL,
          SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden, WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen )
    VALUES
        ( @PluginId, N'AYSD', N'锡膏流转明细', N'SolderPasteDetailQuery', '1', 'Plugin Query.dll', N'', NULL, N'', @MtdId, 1, 0, 0, NULL, 0, GETDATE(), 0 );
END
ELSE
BEGIN
    UPDATE dbo.SysPlugIn
    SET PluginName = N'锡膏流转明细', PluginDescription = N'SolderPasteDetailQuery', MetadataId = @MtdId, PluginType = '1',
        PluginFileName = 'Plugin Query.dll', IsActivity = 1
    WHERE PluginCommand = N'AYSD';
    SELECT TOP 1 @PluginId = PluginId FROM dbo.SysPlugIn WHERE PluginCommand = N'AYSD';
END;

-- 6. 翻译行 SysText：插件按 PluginId，字段组按组名，条件按 FieldName
--    插件那一行是客户端「插件多语言翻译」区唯一认的行，漏了整片空白
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = @PluginId)
    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )
    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', @PluginId, N'', N'Solder Paste Detail', N'锡膏流转明细', N'锡膏流转明细', GETDATE() );
ELSE
    UPDATE dbo.SysText SET Text1 = N'Solder Paste Detail', Text2 = N'锡膏流转明细', Text3 = N'锡膏流转明细' WHERE TextOwner = N'[Public Text]' AND TextModule = @PluginId;

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = N'SolderPasteDetail Default Group')
    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )
    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', N'SolderPasteDetail Default Group', N'', N'Solder Paste Detail', N'锡膏流转明细', N'锡膏流转明细', GETDATE() );
ELSE
    UPDATE dbo.SysText SET Text1 = N'Solder Paste Detail', Text2 = N'锡膏流转明细', Text3 = N'锡膏流转明细' WHERE TextOwner = N'[Public Text]' AND TextModule = N'SolderPasteDetail Default Group';

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = N'AccessoryBarcodeScan')
    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )
    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', N'AccessoryBarcodeScan', N'', N'Accessory Barcode', N'辅料条码', N'辅料条码', GETDATE() );
ELSE
    UPDATE dbo.SysText SET Text1 = N'Accessory Barcode', Text2 = N'辅料条码', Text3 = N'辅料条码' WHERE TextOwner = N'[Public Text]' AND TextModule = N'AccessoryBarcodeScan';
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = N'ProductName')
    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )
    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', N'ProductName', N'', N'Product Name', N'产品名称', N'产品名称', GETDATE() );
ELSE
    UPDATE dbo.SysText SET Text1 = N'Product Name', Text2 = N'产品名称', Text3 = N'产品名称' WHERE TextOwner = N'[Public Text]' AND TextModule = N'ProductName';
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = N'WorkcenterName')
    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )
    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', N'WorkcenterName', N'', N'Workcenter', N'线体', N'线体', GETDATE() );
ELSE
    UPDATE dbo.SysText SET Text1 = N'Workcenter', Text2 = N'线体', Text3 = N'线体' WHERE TextOwner = N'[Public Text]' AND TextModule = N'WorkcenterName';
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = N'DateFrom')
    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )
    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', N'DateFrom', N'', N'Start Date', N'开始日期', N'开始日期', GETDATE() );
ELSE
    UPDATE dbo.SysText SET Text1 = N'Start Date', Text2 = N'开始日期', Text3 = N'开始日期' WHERE TextOwner = N'[Public Text]' AND TextModule = N'DateFrom';
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = N'DateTo')
    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )
    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', N'DateTo', N'', N'End Date', N'结束日期', N'结束日期', GETDATE() );
ELSE
    UPDATE dbo.SysText SET Text1 = N'End Date', Text2 = N'结束日期', Text3 = N'结束日期' WHERE TextOwner = N'[Public Text]' AND TextModule = N'DateTo';

PRINT N'查询元对象已就绪：元对象=' + @MtdId + N' 字段组=' + @MfgId + N' 插件=' + @PluginId;
