-- =============================================
-- Description:	SKD 成品订单查询报表 —— 查询元对象（模板）
-- Remark:		占位符由 config/gen_config.py 按目标库实时计算后替换。
--              单页签；条件 CreateTimeFrom / CreateTimeTo / Customer / AssemblyType；
--              取数过程 Query_SKDOrderQueryDoMethod（一单一行，子部件为子查询列）。
--              幂等：按名称查已存在对象复用，不重复插入。
-- =============================================

DECLARE @MtdId CHAR(12) = '';
DECLARE @PlugId CHAR(12) = '';
DECLARE @GrpId CHAR(12) = '';
DECLARE @I_Error NVARCHAR(400) = N'';

------------------------------------------------------------
-- 1. 插件（Plugin Query.dll）
------------------------------------------------------------
SELECT TOP 1 @PlugId = PluginId FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand) = 'SKD19';
IF ISNULL(@PlugId, '') = ''
BEGIN
    SET @PlugId = '{{SPI_ID}}';
    INSERT INTO dbo.SysPlugIn
        (PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
         PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
         WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen)
    VALUES
        (@PlugId, 'SKD19', N'SKD成品订单查询', N'SKDOrderQuery',
         '1', 'Plugin Query.dll', '', '            ', '', '', 1, 0, 0, '            ', 0, GETDATE(), NULL);
END;

------------------------------------------------------------
-- 2. 元对象
------------------------------------------------------------
SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = 'SKDOrderQuery';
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
        (@MtdId, 'SKDOrderQuery', N'SKD成品订单查询', '10', 1,
         1, 0, 1, 0, 'SOB1000000TO',
         '', '', '', '', '', NULL, '',
         1, 0, 0, '', '', 0, 120, 1, '',
         GETDATE(), 0, NULL, NULL, NULL, NULL);
END;

-- 把插件挂到元对象上
UPDATE dbo.SysPlugIn SET MetadataId = @MtdId
WHERE PluginId = @PlugId;

------------------------------------------------------------
-- 3. 元字段组（页签）
------------------------------------------------------------
SELECT TOP 1 @GrpId = MetadataFieldGroupId
FROM dbo.SysMetadataFieldGroup
WHERE RTRIM(MetadataId) = RTRIM(@MtdId) AND FieldGroupName = N'SKD成品订单查询';

IF ISNULL(@GrpId, '') = ''
BEGIN
    SET @GrpId = '{{MFG_ID1}}';
    INSERT INTO dbo.SysMetadataFieldGroup
        (MetadataFieldGroupId, MetadataId, FieldGroupSequence, IsActivity, FieldGroupName,
         FieldGroupHeight, ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected,
         IsHidden, AccessCode, CreateDate)
    VALUES
        (@GrpId, @MtdId, '01', 1, N'SKD成品订单查询',
         500, 1, 200, 20, 0, 0,
         0, '', GETDATE());
END;

------------------------------------------------------------
-- 4. 查询条件字段（SysMetadataQuery）
------------------------------------------------------------
IF OBJECT_ID(N'tempdb..#QField') IS NOT NULL DROP TABLE #QField;

CREATE TABLE #QField
(
    Id            CHAR(12) NOT NULL,
    FieldName     NVARCHAR(50) NOT NULL,
    DataType      VARCHAR(4) NOT NULL,
    FieldSequence VARCHAR(4) NOT NULL
);

INSERT INTO #QField (Id, FieldName, DataType, FieldSequence)
VALUES
    ('{{SMQ_ID1}}', N'CreateTimeFrom', 'D', '01'),
    ('{{SMQ_ID2}}', N'CreateTimeTo',   'D', '02'),
    ('{{SMQ_ID3}}', N'Customer',       'C', '03'),
    ('{{SMQ_ID4}}', N'AssemblyType',   'C', '04');

DECLARE @i INT = 1;
DECLARE @n INT = ( SELECT COUNT(*) FROM #QField );
DECLARE @QId CHAR(12), @QFld NVARCHAR(50), @QType VARCHAR(4), @QSeq VARCHAR(4);

WHILE @i <= @n
BEGIN
    SELECT @QId = Id, @QFld = FieldName, @QType = DataType, @QSeq = FieldSequence
    FROM    #QField
    ORDER BY Id
    OFFSET (@i - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    IF NOT EXISTS ( SELECT 1
                    FROM    dbo.SysMetadataQuery Q
                    WHERE   RTRIM(Q.MetadataFieldGroupId) = RTRIM(@GrpId)
                    AND     Q.FieldName = @QFld )
    BEGIN
        INSERT INTO dbo.SysMetadataQuery
            (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence,
             LinkToValueListField, IsValueListUsage, ControlLine, ValueList,
             IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
        VALUES
            (@QId, @GrpId, @QFld, @QType, @QSeq,
             '', 0, NULL, '',
             0, 0, 0, 0, GETDATE());
    END;

    SET @i = @i + 1;
END;

DROP TABLE #QField;

------------------------------------------------------------
-- 5. 按钮（SysMetadataMethod）
------------------------------------------------------------
IF NOT EXISTS ( SELECT 1 FROM dbo.SysMetadataMethod
                WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId)
                AND   MethodName = N'SKD成品订单查询' )
BEGIN
    INSERT INTO dbo.SysMetadataMethod
        (MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod,
         IsBeforeRunningConfirm, PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView,
         DefaultChart, MainViewParameter, AccessCode, DialogParameter, Protected, IsAutoRunQuery,
         QueryMargedField, QuerySummaryField, QueryColorControl, IsShowRowIndex, IsRunSubQuery,
         SubQuerySQLMethod, SubQueryParameter, SubQueryColorControl, IsPrintMethod, IsPreview,
         LabelLeftMargin, LabelTopMargin, LabelFileSP, LabelFileName, IsWriteToPort,
         IsShowDataSetWindow, PortNumber, CreateDate, IsRunWithSub, UDialogParameter)
    VALUES
        ('{{SMM_ID1}}', @GrpId, '01', N'SKD成品订单查询', N'Query_SKDOrderQueryDoMethod',
         0, '', 1, 0,
         '', N'CreateTimeFrom,CreateTimeTo,Customer,AssemblyType', '', '', NULL, 0,
         '', '', '', 0, 1,
         N'Query_SKDOrderSubQueryDoMethod', N'SKDOrderInfoId', '', 0, 1,
         0, 0, '', '', 0,
         0, '', GETDATE(), NULL, NULL);
END;

------------------------------------------------------------
-- 6. 文案（条件标题、页签名、按钮文字走 SysText，TextOwner='[Public Text]'）
------------------------------------------------------------
IF OBJECT_ID(N'tempdb..#Txt') IS NOT NULL DROP TABLE #Txt;

CREATE TABLE #Txt
(
    Id       CHAR(12) NOT NULL,
    Module   NVARCHAR(100) NOT NULL,
    Eng      NVARCHAR(200) NOT NULL,
    Simp     NVARCHAR(200) NOT NULL,
    Trad     NVARCHAR(200) NOT NULL
);

INSERT INTO #Txt (Id, Module, Eng, Simp, Trad)
VALUES
    ('{{STX_ID1}}', N'CreateTimeFrom', N'CreateTimeFrom', N'开始时间', N'開始時間'),
    ('{{STX_ID2}}', N'CreateTimeTo',   N'CreateTimeTo',   N'结束时间', N'結束時間'),
    ('{{STX_ID3}}', N'SKD成品订单查询', N'SKDOrderQuery',  N'SKD成品订单查询', N'SKD成品訂單查詢');

DECLARE @t INT = 1;
DECLARE @tn INT = ( SELECT COUNT(*) FROM #Txt );
DECLARE @TId CHAR(12), @TMod NVARCHAR(100), @TEng NVARCHAR(200), @TSimp NVARCHAR(200), @TTrad NVARCHAR(200);

WHILE @t <= @tn
BEGIN
    SELECT @TId = Id, @TMod = Module, @TEng = Eng, @TSimp = Simp, @TTrad = Trad
    FROM    #Txt
    ORDER BY Id
    OFFSET (@t - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    IF EXISTS ( SELECT 1 FROM dbo.SysText WITH (NOLOCK)
                WHERE TextOwner = '[Public Text]' AND TextModule = @TMod )
    BEGIN
        -- 已有公共文案不覆盖非空中文
        UPDATE dbo.SysText
        SET    Text2 = CASE WHEN ISNULL(Text2, N'') = N'' THEN @TSimp ELSE Text2 END,
               Text3 = CASE WHEN ISNULL(Text3, N'') = N'' THEN @TTrad ELSE Text3 END
        WHERE  TextOwner = '[Public Text]' AND TextModule = @TMod;
    END
    ELSE
    BEGIN
        INSERT INTO dbo.SysText
            (SysTextId, TextOwner, TextModule, Text1, Text2, Text3, CreateDate, Protected)
        VALUES
            (@TId, '[Public Text]', @TMod, @TEng, @TSimp, @TTrad, GETDATE(), 0);
    END;

    SET @t = @t + 1;
END;

DROP TABLE #Txt;

-- 插件多语言翻译：TextModule 必须是插件主键 PluginId（不是插件名/命令）
IF NOT EXISTS ( SELECT 1 FROM dbo.SysText WITH (NOLOCK)
                WHERE TextOwner = '[Public Text]' AND TextModule = @PlugId )
BEGIN
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, Text1, Text2, Text3, CreateDate, Protected)
    VALUES
        ('{{STX_ID4}}', '[Public Text]', @PlugId,
         N'SKD Finished Goods Order Query', N'SKD成品订单查询', N'SKD成品訂單查詢', GETDATE(), 0);
END;

------------------------------------------------------------
-- 7. 核对
------------------------------------------------------------
SELECT '插件' AS Kind, PluginId AS Id, RTRIM(PluginCommand) AS Cmd, PluginName AS Name, MetadataId AS Ref FROM dbo.SysPlugIn WHERE PluginId = @PlugId;
SELECT '元对象' AS Kind, MetadataId AS Id, MetadataName AS Name, ObjectId AS Ref FROM dbo.SysMetadata WHERE MetadataId = @MtdId;
SELECT '页签' AS Kind, MetadataFieldGroupId AS Id, FieldGroupSequence AS Seq, FieldGroupName AS Name FROM dbo.SysMetadataFieldGroup WHERE RTRIM(MetadataId) = RTRIM(@MtdId) ORDER BY FieldGroupSequence;
SELECT '条件' AS Kind, Q.MetadataQueryId AS Id, G.FieldGroupName AS Grp, Q.FieldName AS Name, Q.FieldSequence AS Seq FROM dbo.SysMetadataQuery Q JOIN dbo.SysMetadataFieldGroup G ON RTRIM(Q.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId) WHERE RTRIM(G.MetadataId) = RTRIM(@MtdId) ORDER BY G.FieldGroupSequence, Q.FieldSequence;
SELECT '按钮' AS Kind, M.MetadataMethodId AS Id, G.FieldGroupName AS Grp, M.MethodName AS Name, M.SQLDoMethod AS ProcName, M.MainViewParameter FROM dbo.SysMetadataMethod M JOIN dbo.SysMetadataFieldGroup G ON RTRIM(M.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId) WHERE RTRIM(G.MetadataId) = RTRIM(@MtdId) ORDER BY G.FieldGroupSequence, M.MethodSequence;
SELECT '文案' AS Kind, SysTextId AS Id, TextModule AS Module, Text1, Text2, Text3 FROM dbo.SysText WHERE TextOwner = '[Public Text]' AND TextModule IN (N'CreateTimeFrom', N'CreateTimeTo', N'Customer', N'AssemblyType', N'SKD成品订单查询', @PlugId) ORDER BY TextModule;
GO
