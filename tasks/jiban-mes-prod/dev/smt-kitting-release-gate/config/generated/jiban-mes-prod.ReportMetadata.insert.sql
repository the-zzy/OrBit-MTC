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
    SET @PlugId = 'SPI10000034N';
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
    SET @MtdId = 'MTD1000002F5';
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
    ('MFG1000002XE', N'套料核对记录', '01');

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
    ('SMQ1000001Z5',  N'套料核对记录', N'BeginDate',     'D', '01'),
    ('SMQ1000001Z6',  N'套料核对记录', N'EndDate',       'D', '02'),
    ('SMQ1000001Z7',  N'套料核对记录', N'ShiftCode',     'C', '03'),
    ('SMQ1000001Z8',  N'套料核对记录', N'MachineNumber', 'C', '04'),
    ('SMQ1000001Z9',  N'套料核对记录', N'MOName',        'C', '05'),
    ('SMQ1000001ZA',  N'套料核对记录', N'ResultStatus',  'C', '06');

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
    ('SMM100000377', N'套料核对记录', '01', N'核对流水',   N'PDA_SMTKittingLogQueryDoMethod',          N'BeginDate,EndDate,ShiftCode,MachineNumber,MOName,ResultStatus'),
    ('SMM100000378', N'套料核对记录', '02', N'未闭环NG',   N'PDA_SMTKittingOpenNGQueryDoMethod',        N'BeginDate,EndDate,MachineNumber,MOName'),
    ('SMM100000379', N'套料核对记录', '03', N'按班汇总',   N'PDA_SMTKittingShiftSummaryQueryDoMethod',  N'BeginDate,EndDate,ShiftCode,MOName'),
    ('SMM10000037A', N'套料核对记录', '04', N'按班推送',   N'PDA_SMTKittingShiftPushDoMethod',         N'BeginDate,EndDate,ShiftCode');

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
-- 5.1 文案（条件标题、页签名走 SysText.Text2，TextOwner='[Public Text]'）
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
    ('STX10000D9OA', N'BeginDate',     N'BeginDate',     N'开始日期', N'開始日期'),
    ('STX10000D9OB', N'EndDate',       N'EndDate',       N'结束日期', N'結束日期'),
    ('STX10000D9OC', N'ShiftCode',     N'ShiftCode',     N'班次',     N'班次'),
    ('STX10000D9OD', N'MachineNumber', N'MachineNumber', N'机台编号', N'機台編號'),
    ('STX10000D9OE', N'MOName',        N'MOName',        N'工单号',   N'工單號'),
    ('STX10000D9OF', N'ResultStatus',  N'ResultStatus',  N'核对结论', N'核對結論'),
    ('STX10000D9OG', N'套料核对记录',  N'SMTKittingAuditRecord', N'套料核对记录', N'套料核對記錄'),
    -- 插件名的多语言翻译（客户端「插件多语言翻译」区读这一行；缺了那一区就是空白）
    ('STX10000D9OH', N'SMT套料检查报表', N'SMT Kitting Audit Report', N'SMT套料检查报表', N'SMT套料檢查報表');

DECLARE @t INT = 1;
DECLARE @tn INT = ( SELECT COUNT(*) FROM #Txt );
DECLARE @TId CHAR(12), @TMod NVARCHAR(100), @TEng NVARCHAR(200), @TSimp NVARCHAR(200), @TTrad NVARCHAR(200);

WHILE @t <= @tn
BEGIN
    SELECT @TId = Id, @TMod = Module, @TEng = Eng, @TSimp = Simp, @TTrad = Trad
    FROM    #Txt
    ORDER BY Id
    OFFSET (@t - 1) ROWS FETCH NEXT 1 ROWS ONLY;

    IF EXISTS ( SELECT 1 FROM dbo.SysText t WITH (NOLOCK)
                WHERE t.TextOwner = '[Public Text]' AND t.TextModule = @TMod )
    BEGIN
        UPDATE dbo.SysText
        SET    Text1 = @TEng, Text2 = @TSimp, Text3 = @TTrad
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

------------------------------------------------------------
-- 6. 核对
------------------------------------------------------------
SELECT '插件' AS Kind, PluginId AS Id, PluginCommand AS Cmd, PluginName AS Name, MetadataId AS Ref FROM dbo.SysPlugIn WHERE PluginId = @PlugId;
SELECT '元对象' AS Kind, MetadataId AS Id, MetadataName AS Name, ObjectId AS Ref FROM dbo.SysMetadata WHERE MetadataId = @MtdId;
SELECT '页签' AS Kind, MetadataFieldGroupId AS Id, FieldGroupSequence AS Seq, FieldGroupName AS Name FROM dbo.SysMetadataFieldGroup WHERE RTRIM(MetadataId) = RTRIM(@MtdId) ORDER BY FieldGroupSequence;
SELECT '条件' AS Kind, Q.MetadataQueryId AS Id, G.FieldGroupName AS Grp, Q.FieldName AS Name, Q.FieldSequence AS Seq FROM dbo.SysMetadataQuery Q JOIN dbo.SysMetadataFieldGroup G ON RTRIM(Q.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId) WHERE RTRIM(G.MetadataId) = RTRIM(@MtdId) ORDER BY G.FieldGroupSequence, Q.FieldSequence;
SELECT '按钮' AS Kind, M.MetadataMethodId AS Id, G.FieldGroupName AS Grp, M.MethodName AS Name, M.SQLDoMethod AS ProcName FROM dbo.SysMetadataMethod M JOIN dbo.SysMetadataFieldGroup G ON RTRIM(M.MetadataFieldGroupId) = RTRIM(G.MetadataFieldGroupId) WHERE RTRIM(G.MetadataId) = RTRIM(@MtdId) ORDER BY G.FieldGroupSequence, M.MethodSequence;
GO
