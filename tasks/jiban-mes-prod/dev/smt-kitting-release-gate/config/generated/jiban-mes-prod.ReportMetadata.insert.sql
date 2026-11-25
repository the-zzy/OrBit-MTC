-- =============================================
-- Description:	SMT 套料检查报表 —— 查询元对象（模板）
-- Remark:		占位符（双花括号包 XXX_ID）由 config/gen_config.py 按目标库实时计算后替换，
--              正式库与测试库的 ID 计数器不同，必须生成后再执行。
--              三个页签（层）：
--                01 核对流水   → PDA_SMTKittingLogQueryDoMethod
--                02 未闭环NG   → PDA_SMTKittingOpenNGQueryDoMethod
--                03 按班汇总   → PDA_SMTKittingShiftSummaryQueryDoMethod（另有「按班推送」按钮）
--              幂等：按名称查已存在对象复用，不重复插入。
--              注意：菜单挂载（SysMenu）待客户指定用户组后单独执行 config/ReportMenu.insert.sql.tpl。
-- =============================================

DECLARE @MtdId CHAR(12) = '';
DECLARE @PlugId CHAR(12) = '';
DECLARE @GrpId CHAR(12) = '';
DECLARE @I_Error NVARCHAR(400) = '';

------------------------------------------------------------
-- 1. 插件（Plugin Query.dll）
------------------------------------------------------------
SELECT TOP 1 @PlugId = PluginId FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand) = 'SKRP';
IF ISNULL(@PlugId, '') = ''
BEGIN
    SET @PlugId = 'SPI10000034L';
    INSERT INTO dbo.SysPlugIn
        (PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
         PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
         WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen)
    VALUES
        (@PlugId, 'SKRP ', N'SMT套料检查报表', N'SMT套料放行门禁 核对流水/未闭环NG/按班汇总',
         '1', 'Plugin Query.dll', '', '            ', '', '', 1, 0, 0, '            ', 0, GETDATE(), NULL);
END;

------------------------------------------------------------
-- 2. 元对象
------------------------------------------------------------
SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = 'SMTKittingAuditReport';
IF ISNULL(@MtdId, '') = ''
BEGIN
    SET @MtdId = 'MTD1000002F2';
    INSERT INTO dbo.SysMetadata
        (MetadataId, MetadataName, MetadataDescription, MetadataMajorVersion, MetadataMinorVersion,
         IsActivity, IsFullReadOnly, IsTreeViewStyle, IsMultiPageSupport, ObjectId,
         TreeView, SubTreeView, MainView, MainSave, MainDelete, FilterField, Sequence,
         IsEnterKeySupport, IsShowModifyHistory, IsMergeSameCell, TreeViewMargedField,
         ParentMetadataId, Protected, TreeWidth, TreeColumnCount, TreeViewColorControl,
         CreateDate, IsHidden, IsRunObjectScript, ObjectScript, ScriptImportDll, MainViewKanbanId)
    VALUES
        (@MtdId, 'SMTKittingAuditReport', N'SMT套料检查报表', '10', 1,
         1, 1, 1, 0, 'SOB1000000TO',
         '', '', '', '', '', NULL, '',
         1, 1, 0, '', '', 0, 120, 1, '',
         GETDATE(), 0, NULL, NULL, NULL, NULL);
END;

-- 把插件挂到元对象上
UPDATE dbo.SysPlugIn SET MetadataId = @MtdId
WHERE PluginId = @PlugId;

------------------------------------------------------------
-- 3. 元字段组（三个页签）
------------------------------------------------------------
IF OBJECT_ID(N'tempdb..#MtdGroup') IS NOT NULL DROP TABLE #MtdGroup;

CREATE TABLE #MtdGroup
(
    Id       CHAR(12) NOT NULL,
    GrpName  NVARCHAR(50) NOT NULL,
    GrpSeq   VARCHAR(4) NOT NULL
);

INSERT INTO #MtdGroup (Id, GrpName, GrpSeq)
VALUES
    ('MFG1000002XB', N'核对流水', '01'),
    ('MFG1000002XC', N'未闭环NG', '02'),
    ('MFG1000002XD', N'按班汇总', '03');

DECLARE @g INT = 1;
DECLARE @gn INT = ( SELECT COUNT(*) FROM #MtdGroup );
DECLARE @GId CHAR(12), @GName NVARCHAR(50), @GSeq VARCHAR(4);

WHILE @g <= @gn
BEGIN
    SELECT @GId = Id, @GName = GrpName, @GSeq = GrpSeq
    FROM    #MtdGroup
    ORDER BY Id
    OFFSET (@g - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    IF NOT EXISTS ( SELECT 1 FROM dbo.SysMetadataFieldGroup
                    WHERE RTRIM(MetadataId) = RTRIM(@MtdId) AND FieldGroupName = @GName )
    BEGIN
        INSERT INTO dbo.SysMetadataFieldGroup
            (MetadataFieldGroupId, MetadataId, FieldGroupSequence, IsActivity, FieldGroupName,
             FieldGroupHeight, ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected,
             IsHidden, AccessCode, CreateDate)
        VALUES
            (@GId, @MtdId, @GSeq, 1, @GName,
             500, 1, 200, 20, 0, 0,
             0, '', GETDATE());
    END;

    SET @g = @g + 1;
END;

DROP TABLE #MtdGroup;

------------------------------------------------------------
-- 4. 查询条件字段（SysMetadataQuery）
------------------------------------------------------------
IF OBJECT_ID(N'tempdb..#QField') IS NOT NULL DROP TABLE #QField;

CREATE TABLE #QField
(
    Id            CHAR(12) NOT NULL,
    GrpName       NVARCHAR(50) NOT NULL,
    FieldName     NVARCHAR(50) NOT NULL,
    DataType      VARCHAR(4) NOT NULL,
    FieldSequence VARCHAR(4) NOT NULL
);

INSERT INTO #QField (Id, GrpName, FieldName, DataType, FieldSequence)
VALUES
    ('SMQ1000001YZ',  N'核对流水', N'BeginDate',     'D', '01'),
    ('SMQ1000001Z0',  N'核对流水', N'EndDate',       'D', '02'),
    ('SMQ1000001Z1',  N'核对流水', N'ShiftCode',     'C', '03'),
    ('SMQ1000001Z2',  N'核对流水', N'MachineNumber', 'C', '04'),
    ('SMQ1000001Z3',  N'核对流水', N'MOName',        'C', '05'),
    ('SMQ1000001Z4',  N'核对流水', N'ResultStatus',  'C', '06'),
    ('SMQ1000001Z5',  N'未闭环NG', N'BeginDate',     'D', '01'),
    ('SMQ1000001Z6',  N'未闭环NG', N'EndDate',       'D', '02'),
    ('SMQ1000001Z7',  N'未闭环NG', N'MachineNumber', 'C', '03'),
    ('SMQ1000001Z8', N'按班汇总', N'BeginDate',     'D', '01'),
    ('SMQ1000001Z9', N'按班汇总', N'EndDate',       'D', '02'),
    ('SMQ1000001ZA', N'按班汇总', N'ShiftCode',     'C', '03');

DECLARE @i INT = 1;
DECLARE @n INT = ( SELECT COUNT(*) FROM #QField );
DECLARE @QId CHAR(12), @QGrp NVARCHAR(50), @QFld NVARCHAR(50), @QType VARCHAR(4), @QSeq VARCHAR(4);

WHILE @i <= @n
BEGIN
    SELECT @QId = Id, @QGrp = GrpName, @QFld = FieldName, @QType = DataType, @QSeq = FieldSequence
    FROM    #QField
    ORDER BY Id
    OFFSET (@i - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    -- 注意：SELECT TOP 1 查不到行时变量不会被置空，必须先重置
    SET @GrpId = '';

    SELECT TOP 1 @GrpId = MetadataFieldGroupId
    FROM    dbo.SysMetadataFieldGroup
    WHERE   RTRIM(MetadataId) = RTRIM(@MtdId) AND FieldGroupName = @QGrp;

    IF ISNULL(@GrpId, '') = ''
    BEGIN
        SET @I_Error = N'找不到元字段组: ' + @QGrp;
        THROW 50001, @I_Error, 1;
    END;

    IF NOT EXISTS ( SELECT 1
                    FROM    dbo.SysMetadataQuery Q
                    JOIN    dbo.SysMetadataFieldGroup G
                            ON RTRIM(Q.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId)
                    WHERE   RTRIM(G.MetadataId) = RTRIM(@MtdId)
                    AND     G.FieldGroupName = @QGrp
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
IF OBJECT_ID(N'tempdb..#MtdMethod') IS NOT NULL DROP TABLE #MtdMethod;

CREATE TABLE #MtdMethod
(
    Id                CHAR(12) NOT NULL,
    GrpName           NVARCHAR(50) NOT NULL,
    MethodSequence    VARCHAR(4) NOT NULL,
    MethodName        NVARCHAR(50) NOT NULL,
    SQLDoMethod       NVARCHAR(100) NOT NULL,
    MainViewParameter NVARCHAR(500) NOT NULL
);

INSERT INTO #MtdMethod (Id, GrpName, MethodSequence, MethodName, SQLDoMethod, MainViewParameter)
VALUES
    ('SMM100000373', N'核对流水', '01', N'核对流水',   N'PDA_SMTKittingLogQueryDoMethod',          N'BeginDate,EndDate,ShiftCode,MachineNumber,MOName,ResultStatus'),
    ('SMM100000374', N'未闭环NG', '01', N'未闭环NG',   N'PDA_SMTKittingOpenNGQueryDoMethod',        N'BeginDate,EndDate,MachineNumber'),
    ('SMM100000375', N'按班汇总', '01', N'按班汇总',   N'PDA_SMTKittingShiftSummaryQueryDoMethod',  N'BeginDate,EndDate,ShiftCode'),
    ('SMM100000376', N'按班汇总', '02', N'按班推送',   N'PDA_SMTKittingShiftPushDoMethod',         N'BeginDate,EndDate,ShiftCode');

DECLARE @j INT = 1;
DECLARE @m INT = ( SELECT COUNT(*) FROM #MtdMethod );
DECLARE @Mid CHAR(12), @MGrp NVARCHAR(50), @MSeq VARCHAR(4), @MName NVARCHAR(50), @MProc NVARCHAR(100), @MParams NVARCHAR(500);

WHILE @j <= @m
BEGIN
    SELECT @Mid = Id, @MGrp = GrpName, @MSeq = MethodSequence, @MName = MethodName,
           @MProc = SQLDoMethod, @MParams = MainViewParameter
    FROM    #MtdMethod
    ORDER BY Id
    OFFSET (@j - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    -- 注意：SELECT TOP 1 查不到行时变量不会被置空，必须先重置
    SET @GrpId = '';

    SELECT TOP 1 @GrpId = MetadataFieldGroupId
    FROM    dbo.SysMetadataFieldGroup
    WHERE   RTRIM(MetadataId) = RTRIM(@MtdId) AND FieldGroupName = @MGrp;

    IF ISNULL(@GrpId, '') = ''
    BEGIN
        SET @I_Error = N'找不到元字段组: ' + @MGrp;
        THROW 50002, @I_Error, 1;
    END;

    IF NOT EXISTS ( SELECT 1
                    FROM    dbo.SysMetadataMethod M
                    JOIN    dbo.SysMetadataFieldGroup G
                            ON RTRIM(M.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId)
                    WHERE   RTRIM(G.MetadataId) = RTRIM(@MtdId)
                    AND     G.FieldGroupName = @MGrp
                    AND     M.MethodName = @MName )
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
            (@Mid, @GrpId, @MSeq, @MName, @MProc,
             0, '', 1, 0,
             '', @MParams, '', '', NULL, 0,
             '', '', '', 0, 0,
             '', '', '', 0, 1,
             0, 0, '', '', 0,
             0, '', GETDATE(), NULL, NULL);
    END;

    SET @j = @j + 1;
END;

DROP TABLE #MtdMethod;

------------------------------------------------------------
-- 6. 核对
------------------------------------------------------------
SELECT '插件' AS Kind, PluginId AS Id, PluginCommand AS Cmd, PluginName AS Name, MetadataId AS Ref FROM dbo.SysPlugIn WHERE PluginId = @PlugId;
SELECT '元对象' AS Kind, MetadataId AS Id, MetadataName AS Name, ObjectId AS Ref FROM dbo.SysMetadata WHERE MetadataId = @MtdId;
SELECT '页签' AS Kind, MetadataFieldGroupId AS Id, FieldGroupSequence AS Seq, FieldGroupName AS Name FROM dbo.SysMetadataFieldGroup WHERE RTRIM(MetadataId) = RTRIM(@MtdId) ORDER BY FieldGroupSequence;
SELECT '条件' AS Kind, Q.MetadataQueryId AS Id, G.FieldGroupName AS Grp, Q.FieldName AS Name, Q.FieldSequence AS Seq FROM dbo.SysMetadataQuery Q JOIN dbo.SysMetadataFieldGroup G ON RTRIM(Q.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId) WHERE RTRIM(G.MetadataId) = RTRIM(@MtdId) ORDER BY G.FieldGroupSequence, Q.FieldSequence;
SELECT '按钮' AS Kind, M.MetadataMethodId AS Id, G.FieldGroupName AS Grp, M.MethodName AS Name, M.SQLDoMethod AS ProcName FROM dbo.SysMetadataMethod M JOIN dbo.SysMetadataFieldGroup G ON RTRIM(M.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId) WHERE RTRIM(G.MetadataId) = RTRIM(@MtdId) ORDER BY G.FieldGroupSequence, M.MethodSequence;
GO
