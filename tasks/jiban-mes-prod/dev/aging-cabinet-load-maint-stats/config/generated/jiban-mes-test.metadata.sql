/* ============================================================
 * 老化柜负载维保统计 —— 查询元对象配置（幂等）
 * 对象：AgingCabinetLoadMaintStats   插件命令：ACLWB   插件：Plugin Query.dll
 *
 * {{...}} 是按目标库实时计算的 ID（config/gen_config.py 生成），
 * 不要硬编码：正式库与测试库计数器不同，硬编码会撞号。
 *
 * 幂等：按**名字**判断存在与否（不按 ID）；查名字 → 没有才插 → 用查到的 ID 往下走。
 * ⚠️ SELECT TOP 1 @var = ... 查不到行时变量不会被置空 → 每次查之前先 SET @var = ''。
 *
 * 执行顺序：必须在 proc/Query_AgingCabinetLoadMaintStatsDoMethod.sql 之后。
 * ============================================================ */

SET NOCOUNT ON;

/* ---------- 1. 插件 SysPlugIn ---------- */
DECLARE @PluginId CHAR(12) = '';
SELECT TOP 1 @PluginId = PluginId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'ACLWB';
IF ISNULL(@PluginId, '') = ''
BEGIN
    SET @PluginId = 'SPI10000034B';
    INSERT INTO dbo.SysPlugIn
        (PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
         PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
         WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen)
    VALUES
        (@PluginId, N'ACLWB', N'老化柜负载维保统计', N'AgingCabinetLoadMaintStats', N'1', N'Plugin Query.dll',
         N'', N'            ', N'', '', 1, 0, 0,
         N'            ', 0, GETDATE(), 0);
END;

/* ---------- 2. 元对象 SysMetadata ---------- */
DECLARE @MtdId CHAR(12) = '';
SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WITH(NOLOCK) WHERE MetadataName = N'AgingCabinetLoadMaintStats';
IF ISNULL(@MtdId, '') = ''
BEGIN
    SET @MtdId = 'MTD1000002EZ';

    /* ObjectId：查询元对象挂公共查询对象；优先用目标库已有的 SOB1000002QG，没有则退回 SOB1000000TO */
    DECLARE @QueryObjId CHAR(12) = '';
    SELECT TOP 1 @QueryObjId = ObjectId FROM dbo.SysObject WITH(NOLOCK) WHERE ObjectId = N'SOB1000002QG';
    IF ISNULL(@QueryObjId, '') = ''
        SET @QueryObjId = N'SOB1000000TO';

    INSERT INTO dbo.SysMetadata
        (MetadataId, MetadataName, MetadataDescription, MetadataMajorVersion, MetadataMinorVersion,
         IsActivity, IsFullReadOnly, IsTreeViewStyle, IsMultiPageSupport, ObjectId, TreeView, SubTreeView,
         MainView, MainSave, MainDelete, FilterField, Sequence, IsEnterKeySupport, IsShowModifyHistory,
         IsMergeSameCell, TreeViewMargedField, ParentMetadataId, Protected, TreeWidth, TreeColumnCount,
         TreeViewColorControl, CreateDate, IsHidden, IsRunObjectScript, ObjectScript, ScriptImportDll, MainViewKanbanId)
    VALUES
        (@MtdId, N'AgingCabinetLoadMaintStats', N'AgingCabinetLoadMaintStats', N'10', 24,
         1, 0, 1, 0, @QueryObjId, N'', N'',
         N'', N'', N'', NULL, N'05', 0, 0,
         0, N'', N'            ', 0, 120, 5,
         N'', GETDATE(), 0, 0, N'', N'', N'            ');
END;

/* 插件指回元对象（插件已存在时也对齐） */
UPDATE dbo.SysPlugIn
SET    MetadataId = @MtdId
WHERE  PluginCommand = N'ACLWB' AND ISNULL(MetadataId, '') <> @MtdId;

/* ---------- 3. 页签 SysMetadataFieldGroup ---------- */
DECLARE @MfgId CHAR(12) = '';
SELECT TOP 1 @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WITH(NOLOCK)
WHERE  MetadataId = @MtdId AND FieldGroupName = N'AgingCabinetLoadMaintStats Default Group';
IF ISNULL(@MfgId, '') = ''
BEGIN
    SET @MfgId = 'MFG1000002X9';
    INSERT INTO dbo.SysMetadataFieldGroup
        (MetadataFieldGroupId, MetadataId, FieldGroupSequence, IsActivity, FieldGroupName, FieldGroupHeight,
         ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected, IsHidden, AccessCode, CreateDate)
    VALUES
        (@MfgId, @MtdId, N'01', 1, N'AgingCabinetLoadMaintStats Default Group', 300,
         1, 200, 20, 0, 0, 0, N'', GETDATE());
END;

/* ---------- 4. 查询条件 SysMetadataQuery ----------
 * FieldName 必须与过程业务参数名一致：
 *   MainViewParameter = 'AssetNum,LoadCode,DateFrom,DateTo'
 * 这四个名字按名传给取数过程，名字对不上就传不进去。 */
DECLARE @qid CHAR(12) = '';
SELECT TOP 1 @qid = MetadataQueryId FROM dbo.SysMetadataQuery WITH(NOLOCK)
WHERE  MetadataFieldGroupId = @MfgId AND FieldName = N'AssetNum';
IF ISNULL(@qid, '') = ''
BEGIN
    SET @qid = 'SMQ1000001Z6';
    INSERT INTO dbo.SysMetadataQuery
        (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
         IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
    VALUES (@qid, @MfgId, N'AssetNum', N'C', N'01', N'', 0, 0, N'', 0, 0, 0, 0, GETDATE());
END;

SET @qid = '';
SELECT TOP 1 @qid = MetadataQueryId FROM dbo.SysMetadataQuery WITH(NOLOCK)
WHERE  MetadataFieldGroupId = @MfgId AND FieldName = N'LoadCode';
IF ISNULL(@qid, '') = ''
BEGIN
    SET @qid = 'SMQ1000001Z7';
    INSERT INTO dbo.SysMetadataQuery
        (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
         IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
    VALUES (@qid, @MfgId, N'LoadCode', N'C', N'02', N'', 0, 0, N'', 0, 0, 0, 0, GETDATE());
END;

SET @qid = '';
SELECT TOP 1 @qid = MetadataQueryId FROM dbo.SysMetadataQuery WITH(NOLOCK)
WHERE  MetadataFieldGroupId = @MfgId AND FieldName = N'DateFrom';
IF ISNULL(@qid, '') = ''
BEGIN
    SET @qid = 'SMQ1000001Z8';
    INSERT INTO dbo.SysMetadataQuery
        (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
         IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
    VALUES (@qid, @MfgId, N'DateFrom', N'D', N'03', N'', 0, 0, N'', 0, 0, 0, 0, GETDATE());
END;

SET @qid = '';
SELECT TOP 1 @qid = MetadataQueryId FROM dbo.SysMetadataQuery WITH(NOLOCK)
WHERE  MetadataFieldGroupId = @MfgId AND FieldName = N'DateTo';
IF ISNULL(@qid, '') = ''
BEGIN
    SET @qid = 'SMQ1000001Z9';
    INSERT INTO dbo.SysMetadataQuery
        (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,
         IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
    VALUES (@qid, @MfgId, N'DateTo', N'D', N'04', N'', 0, 0, N'', 0, 0, 0, 0, GETDATE());
END;

/* ---------- 5. 按钮 SysMetadataMethod ----------
 * 两个按钮跑同一个过程，按 @I_Sender 区分汇总 / 明细。 */
DECLARE @mid CHAR(12) = '';
SELECT TOP 1 @mid = MetadataMethodId FROM dbo.SysMetadataMethod WITH(NOLOCK)
WHERE  MetadataFieldGroupId = @MfgId AND MethodName = N'MaintSummary';
IF ISNULL(@mid, '') = ''
BEGIN
    SET @mid = 'SMM100000375';
    INSERT INTO dbo.SysMetadataMethod
        (MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod,
         IsBeforeRunningConfirm, PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView, DefaultChart,
         MainViewParameter, AccessCode, DialogParameter, Protected, IsAutoRunQuery, QueryMargedField,
         QuerySummaryField, QueryColorControl, IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod,
         SubQueryParameter, SubQueryColorControl, IsPrintMethod, IsPreview, LabelLeftMargin, LabelTopMargin,
         LabelFileSP, LabelFileName, IsWriteToPort, IsShowDataSetWindow, PortNumber, CreateDate, IsRunWithSub, UDialogParameter)
    VALUES
        (@mid, @MfgId, N'05', N'MaintSummary', N'Query_AgingCabinetLoadMaintStatsDoMethod',
         0, N'', 1, 0, N'',
         N'AssetNum,LoadCode,DateFrom,DateTo', N'', N'', 0, 0, N'',
         N'', N'', 0, 0, N'',
         N'', N'', 0, 0, 0, 0, N'', N'', 0, 0, N'LPT1:', GETDATE(), 0, N'');
END;

SET @mid = '';
SELECT TOP 1 @mid = MetadataMethodId FROM dbo.SysMetadataMethod WITH(NOLOCK)
WHERE  MetadataFieldGroupId = @MfgId AND MethodName = N'MaintDetail';
IF ISNULL(@mid, '') = ''
BEGIN
    SET @mid = 'SMM100000376';
    INSERT INTO dbo.SysMetadataMethod
        (MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod,
         IsBeforeRunningConfirm, PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView, DefaultChart,
         MainViewParameter, AccessCode, DialogParameter, Protected, IsAutoRunQuery, QueryMargedField,
         QuerySummaryField, QueryColorControl, IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod,
         SubQueryParameter, SubQueryColorControl, IsPrintMethod, IsPreview, LabelLeftMargin, LabelTopMargin,
         LabelFileSP, LabelFileName, IsWriteToPort, IsShowDataSetWindow, PortNumber, CreateDate, IsRunWithSub, UDialogParameter)
    VALUES
        (@mid, @MfgId, N'10', N'MaintDetail', N'Query_AgingCabinetLoadMaintStatsDoMethod',
         0, N'', 1, 0, N'',
         N'AssetNum,LoadCode,DateFrom,DateTo', N'', N'', 0, 0, N'',
         N'', N'', 0, 0, N'',
         N'', N'', 0, 0, 0, 0, N'', N'', 0, 0, N'LPT1:', GETDATE(), 0, N'');
END;

/* ---------- 6. 回读判据 ---------- */
SELECT N'插件' AS Kind, PluginCommand AS Code, PluginName AS Name FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'ACLWB'
UNION ALL
SELECT N'元对象', MetadataName, MetadataDescription FROM dbo.SysMetadata WITH(NOLOCK) WHERE MetadataId = @MtdId
UNION ALL
SELECT N'页签', FieldGroupName, CONVERT(NVARCHAR(200), FieldGroupHeight) FROM dbo.SysMetadataFieldGroup WITH(NOLOCK) WHERE MetadataFieldGroupId = @MfgId
UNION ALL
SELECT N'查询条件', q.FieldName, q.DataType FROM dbo.SysMetadataQuery q WITH(NOLOCK) WHERE q.MetadataFieldGroupId = @MfgId
UNION ALL
SELECT N'按钮', m.MethodName, m.SQLDoMethod FROM dbo.SysMetadataMethod m WITH(NOLOCK) WHERE m.MetadataFieldGroupId = @MfgId;
