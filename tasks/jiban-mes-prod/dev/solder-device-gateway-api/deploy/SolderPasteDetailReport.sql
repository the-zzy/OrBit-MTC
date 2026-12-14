-- ============================================================
-- 锡膏流转明细报表：挂载脚本（新建查询元 + 字段组 + 查询条件 + 按钮 + 插件）
-- 库：jiban-mes-prod（基板正式）
-- 取数过程：SolderPasteDetailQueryDoMethod.sql（同一批发布）
-- 挂载位置：新建元对象 SolderPasteDetailQuery + 插件 AYSD
--        （不改现有 MTD1000000O9「剩余锡膏明细」——它是按料号汇总的「剩余数」，
--          与本表的逐条码明细是两种东西，混在一起会破坏原报表）
--
-- 取号说明：SysMetadata_PK 等序列的当前值落后于表里已有主键（NEXT VALUE 直接用会撞主键），
--           所以这里用固定高位序号取号（500000 段，表内现有主键序号远低于此，不会冲突）。
-- 回滚：SolderPasteDetailReport.rollback.sql
-- ============================================================

DECLARE @MtdId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadata', 500000);
DECLARE @MfgId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataFieldGroup', 500000);
DECLARE @SmmId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataMethod', 500000);
DECLARE @ObjectId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysPlugIn', 500000);

-- 元对象已存在（首版已发布）时，复用它原有的主键，不重新占号
IF EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery')
    SELECT @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery';

IF EXISTS (SELECT 1 FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId)
    SELECT @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId;

IF EXISTS (SELECT 1 FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId)
    SELECT @SmmId = MetadataMethodId FROM dbo.SysMetadataMethod
    WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = N'SolderPasteDetailQueryDoMethod';

IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE PluginCommand = N'AYSD')
    SELECT @ObjectId = PluginId FROM dbo.SysPlugIn WHERE PluginCommand = N'AYSD';

IF EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataId = @MtdId)
   AND NOT EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery')
BEGIN
    RAISERROR(N'主键占用，SolderPasteDetailReport 终止执行', 16, 1);
    RETURN;
END;

-- ------------------------------------------------------------
-- 1. 元对象登记（SysMetadata）
--    列按实际表结构：MetadataMajorVersion / MetadataMinorVersion，无 ObjectType / ObjectRev
--    ObjectId 指向主数据表 AccessoryOutRefrigerator 的 SysObject（SOB10000016G），
--    与现成查询元（如 MTD1000000O9 指向 AccessoryPickingOutStorage）同一套路
-- ------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery')
BEGIN
    INSERT INTO dbo.SysMetadata
        ( MetadataId, ObjectId, MetadataName, MetadataDescription,
          MetadataMajorVersion, MetadataMinorVersion, IsActivity, IsFullReadOnly,
          IsTreeViewStyle, IsMultiPageSupport, TreeView, SubTreeView, MainView, MainSave, MainDelete,
          FilterField, Sequence, IsEnterKeySupport, IsShowModifyHistory, IsMergeSameCell,
          TreeViewMargedField, ParentMetadataId, Protected, TreeWidth, TreeColumnCount,
          TreeViewColorControl, CreateDate, IsHidden, IsRunObjectScript, MainViewKanbanId )
    VALUES
        ( @MtdId, 'SOB10000016G', N'SolderPasteDetailQuery', N'锡膏流转明细',
          '10', 1, 1, 0,
          1, 0, N'', N'', N'', N'', N'',
          NULL, N'', 1, 1, 0,
          N'', N'            ', 0, 120, 1,
          N'', GETDATE(), 0, NULL, N'' );

    PRINT N'已登记元对象 ' + @MtdId;
END
ELSE
    SELECT @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery';

-- ------------------------------------------------------------
-- 2. 字段组（页签）
--    ColumnCount = 1：查询条件一行一个（与查询报表习惯一致）
-- ------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId)
BEGIN
    INSERT INTO dbo.SysMetadataFieldGroup
        ( MetadataFieldGroupId, MetadataId, FieldGroupName, FieldGroupSequence,
          IsActivity, FieldGroupHeight, ColumnCount, FieldWidth, FieldSpace,
          IsCollapsed, Protected, IsHidden, AccessCode, CreateDate )
    VALUES
        ( @MfgId, @MtdId, N'SolderPasteDetail Default Group', N'01',
          1, 320, 1, 200, 20,
          0, 0, 0, N'', GETDATE() );

    PRINT N'已建字段组 ' + @MfgId;
END
ELSE
BEGIN
    SELECT @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId;

    -- 已存在时统一成「一行一个查询条件」的布局
    UPDATE dbo.SysMetadataFieldGroup
    SET ColumnCount = 1, FieldGroupHeight = 320
    WHERE MetadataFieldGroupId = @MfgId;

    PRINT N'字段组已存在，布局已统一 ' + @MfgId;
END;

-- ------------------------------------------------------------
-- 3. 查询条件（与过程入参一一对应）
-- ------------------------------------------------------------
DECLARE @smq1 CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500001);
DECLARE @smq2 CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500002);
DECLARE @smq3 CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500003);
DECLARE @smq4 CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500004);
DECLARE @smq5 CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', 500005);

-- 已有查询条件就复用原主键，首版已发布时不会撞号
IF EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'AccessoryBarcodeScan')
    SELECT @smq1 = MetadataQueryId FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'AccessoryBarcodeScan';
IF EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'ProductName')
    SELECT @smq2 = MetadataQueryId FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'ProductName';
IF EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'WorkcenterName')
    SELECT @smq3 = MetadataQueryId FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'WorkcenterName';
IF EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateFrom')
    SELECT @smq4 = MetadataQueryId FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateFrom';
IF EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateTo')
    SELECT @smq5 = MetadataQueryId FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateTo';

INSERT INTO dbo.SysMetadataQuery
    ( MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence,
      LinkToValueListField, IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden )
SELECT v.Id, @MfgId, v.FieldName, v.DataType, v.Seq, N'', v.IsValueList, NULL, v.ValueList, 0, 0
FROM (VALUES
    ( @smq1, N'AccessoryBarcodeScan', 'C', '01', 0, N'' ),
    ( @smq2, N'ProductName',          'C', '02', 0, N'' ),
    ( @smq3, N'WorkcenterName',       'C', '03', 1, N'WorkcenterSMT_ViewList' ),
    ( @smq4, N'DateFrom',             'D', '04', 0, N'' ),
    ( @smq5, N'DateTo',               'D', '05', 0, N'' )
) AS v (Id, FieldName, DataType, Seq, IsValueList, ValueList)
WHERE NOT EXISTS (SELECT 1 FROM dbo.SysMetadataQuery q
                  WHERE q.MetadataFieldGroupId = @MfgId AND q.FieldName = v.FieldName);

PRINT N'查询条件已就绪';

-- ------------------------------------------------------------
-- 4. 按钮（Refresh → SolderPasteDetailQueryDoMethod）
-- ------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = N'SolderPasteDetailQueryDoMethod')
BEGIN
    INSERT INTO dbo.SysMetadataMethod
        ( MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod,
          IsBeforeRunningConfirm, PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView,
          DefaultChart, MainViewParameter, AccessCode, DialogParameter, Protected,
          IsAutoRunQuery, QueryMargedField, QuerySummaryField, QueryColorControl,
          IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter, SubQueryColorControl,
          IsPrintMethod, IsPreview, LabelLeftMargin, LabelTopMargin, LabelFileSP, LabelFileName,
          IsWriteToPort, IsShowDataSetWindow, PortNumber, CreateDate, IsRunWithSub, UDialogParameter )
    VALUES
        ( @SmmId, @MfgId, N'01', N'Refresh', N'SolderPasteDetailQueryDoMethod',
          0, N'', 0, 0,
          N'', N'AccessoryBarcodeScan,ProductName,WorkcenterName,DateFrom,DateTo', N'', N'', 0,
          1, N'', N'', N'',
          1, 0, N'', N'', N'',
          0, 1, 0, 0, N'', N'',
          0, 0, N'LPT1:', GETDATE(), 0, N'' );

    PRINT N'已加按钮 ' + @SmmId;
END
ELSE
BEGIN
    -- 已有按钮：补上「主视图/查询参数」（没这栏，界面上的查询条件不会传给过程）
    UPDATE dbo.SysMetadataMethod
    SET MainViewParameter = N'AccessoryBarcodeScan,ProductName,WorkcenterName,DateFrom,DateTo'
    WHERE MetadataMethodId = @SmmId;

    PRINT N'按钮已存在，查询参数已补 ' + @SmmId;
END;

-- ------------------------------------------------------------
-- 5. 插件（AYSD 锡膏流转明细）
--    PluginType 用 '1'：库里 Plugin Query.dll 共 218 个插件，其中 217 个用 '1'
-- ------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE PluginCommand = N'AYSD')
BEGIN
    INSERT INTO dbo.SysPlugIn
        ( PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
          PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
          WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen )
    VALUES
        ( @ObjectId, N'AYSD', N'锡膏流转明细', N'SolderPasteDetailQuery', '1', N'Plugin Query.dll',
          N'', NULL, N'', @MtdId, 1, 0, 0,
          NULL, 0, GETDATE(), 0 );

    PRINT N'已建插件 AYSD';
END

PRINT N'完成：元对象=' + @MtdId + N' 字段组=' + @MfgId;
