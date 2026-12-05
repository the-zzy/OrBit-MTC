-- ============================================================
-- 需求5：套模、工装数量自动补充及申请
-- 静态事务对象：ToolingPrepCheck（工装准备情况核对）
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 功能：选 Excel（PMC DIP-2车间生产计划表）→ 导入落库 → 核对当天工装准备情况
--       主网格：按工具类型汇总（是否满足、差多少）
--       副网格：品号级明细 + 未挂组合标记（差在哪）
--
-- 幂等可重跑：先查在不在，在则 UPDATE 对齐，不在才 INSERT
-- 回滚：同目录 ToolingPrepCheck_page.rollback.sql
-- ============================================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjName NVARCHAR(200) = N'ToolingPrepCheck';
DECLARE @PluginCommand NVARCHAR(5) = N'TPCK';
DECLARE @ParameterName NVARCHAR(200) = N'[MESTXN:ToolingPrepCheck][N]';

-- ================= Step 1：前置校验（页面依赖的过程必须先在库里） =================
IF OBJECT_ID(N'dbo.ToolingPlanImportDoMethod', N'P') IS NULL
BEGIN
    RAISERROR(N'库内没有过程 ToolingPlanImportDoMethod，请先执行 ToolingPlanImportDoMethod.sql', 16, 1);
    RETURN;
END;
IF OBJECT_ID(N'dbo.ToolingPrepCheckDoMethod', N'P') IS NULL
BEGIN
    RAISERROR(N'库内没有过程 ToolingPrepCheckDoMethod，请先执行 ToolingPrepCheckDoMethod.sql', 16, 1);
    RETURN;
END;

-- ================= Step 2：SysParameter 参数映射 =================
DECLARE @ParameterId NVARCHAR(12);

SELECT @ParameterId = ParameterId FROM dbo.SysParameter WITH(NOLOCK)
WHERE ParameterName = @ParameterName;

IF ISNULL(@ParameterId, N'') = N''
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysParameter', @PKID = @ParameterId OUTPUT;
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription,
                                  ParameterValue, ParameterValueEx, Protected)
    VALUES (@ParameterId, @ParameterName, N'工装准备情况核对', @ObjName, N'', 0);
    PRINT N'[Step2] SysParameter 已创建';
END
ELSE
BEGIN
    UPDATE dbo.SysParameter
    SET ParameterDescription = N'工装准备情况核对', ParameterValue = @ObjName, ParameterValueEx = N''
    WHERE ParameterName = @ParameterName;
    PRINT N'[Step2] SysParameter 已存在，已对齐';
END;

-- ================= Step 3：SysPlugIn 插件行 =================
DECLARE @PluginId NVARCHAR(12);

IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = @PluginCommand)
BEGIN
    RAISERROR(N'插件命令 %s 已被占用，换一个未占用的命令', 16, 1, @PluginCommand);
    RETURN;
END;

EXEC dbo.SysGetObjectPKId @ObjectName = N'SysPlugIn', @PKID = @PluginId OUTPUT;
-- 取号保护：SysGetObjectPKId 的序列落后于实际数据，会撞已有行（2026-12-04 实测 SPI10000034M）
WHILE EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginId = @PluginId)
BEGIN
    SET @PluginId = SUBSTRING(CONVERT(char(36), NEWID()), 1, 12);
END;

INSERT INTO dbo.SysPlugIn (
    PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
    PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
    WorkflowId, IsUseWorkflow, IsFullScreen, CreateDate
) VALUES (
    @PluginId, @PluginCommand, N'工装准备情况核对', N'', N'1', N'PluginMESStaticTxn.dll',
    N'', N'', @ParameterName, N'', 1, 0, 0,
    N'', 0, 0, GETDATE()
);
PRINT N'[Step3] 插件已新建：' + @PluginCommand;

-- ================= Step 4：MESTxnObject 对象体 =================
DECLARE @oid CHAR(12);

SELECT @oid = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjName;

IF ISNULL(@oid, '') = ''
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObject', @PKID = @oid OUTPUT;

    INSERT INTO dbo.MESTxnObject (
        MESTxnObjectId, MESTxnObjectName, MESTxnObjectDesc, IsActivity, MESTxnObjectType,
        ColumnCount, FieldWidth, FieldSpace, IsThirdDllUsage, ThirdDllFileName,
        DTxnSubmitParameter, DTxnSubmitTxn, IsDefaultMESTxn, IsStaticRun, IsUserUI,
        IsRunObjectScript, UIStyle, BackgroundPicture, AutoRefreshSec, AccessCode,
        MessageBoxLine, ObjectScript, ScriptImportDll, SOPGroupId, CreateDate
    ) VALUES (
        @oid, @ObjName, N'工装准备情况核对', 1, '50',
        4, 200, 20, 0, N'',
        N'', N'', 0, 1, 1,
        1, N'[BackColor|White]', N'', 0, N'',
        4, N'', N'Microsoft.Office.Interop.Excel.dll', N'', GETDATE()
    );
    PRINT N'[Step4] 事务对象已新建';
END
ELSE
BEGIN
    /* 对象已存在：补 ScriptImportDll（漏了客户端编译报「命名空间 Microsoft 中不存在 Office」） */
    UPDATE dbo.MESTxnObject
    SET ScriptImportDll = N'Microsoft.Office.Interop.Excel.dll'
    WHERE MESTxnObjectId = @oid AND ISNULL(ScriptImportDll, N'') = N'';
    PRINT N'[Step4] 事务对象已存在，ScriptImportDll 已对齐';
END;

-- ================= Step 5：参数行（写全 33 列，不留 NULL） =================
DECLARE @pid CHAR(12);

-- 5.1 FileUrl：Excel 路径（只读显示）
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingFileUrl')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @oid, N'ToolingFileUrl', N'C', N'00',
        0, 0, N'', N'', 1, 0,
        N'', 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[Font|微软雅黑, 9pt][ForeColor|ControlText]', N'[Font|微软雅黑, 9pt][LocationX|8][LocationY|25][SizeHeight|25][SizeWidth|360][ForeColor|ControlText]', N'', N'', GETDATE()
    );
    PRINT N'>> 新增参数 FileUrl';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET DataType = N'C', IsGrid = 0, IsHidden = 0, IsReadOnly = 1, ControlLine = 0,
        ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
        IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
        IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0, MustValueLessThan = 0,
        MustLengthMoreThan = 0, MustLengthLessThan = 0, MustIncludedChar = N'',
        RegularExpression = N'', AccessCode = N'', DefaultValue = N'', DefaultChart = N'',
        UIStyleLabel = N'[Font|微软雅黑, 9pt][ForeColor|ControlText]',
        UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|8][LocationY|25][SizeHeight|25][SizeWidth|360][ForeColor|ControlText]'
    WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingFileUrl';
    PRINT N'>> 参数 FileUrl 已对齐';
END;

-- 5.2 PlanDate：计划日期（默认今天）
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingPlanDate')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @oid, N'ToolingPlanDate', N'D', N'01',
        0, 0, N'', N'', 0, 0,
        N'', 0, 0, 0, 1, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[Font|微软雅黑, 9pt][ForeColor|ControlText]', N'[Font|微软雅黑, 9pt][LocationX|385][LocationY|25][SizeHeight|25][SizeWidth|130][ForeColor|ControlText]', N'', N'', GETDATE()
    );
    PRINT N'>> 新增参数 PlanDate';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET DataType = N'D', IsGrid = 0, IsHidden = 0, IsReadOnly = 0, ControlLine = 0,
        ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
        IsPicture = 0, IsSplitLine = 0, IsShowTime = 1, IsOpenFile = 0, IsSaveValueToLocal = 0,
        IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0, MustValueLessThan = 0,
        MustLengthMoreThan = 0, MustLengthLessThan = 0, MustIncludedChar = N'',
        RegularExpression = N'', AccessCode = N'', DefaultValue = N'', DefaultChart = N'',
        UIStyleLabel = N'[Font|微软雅黑, 9pt][ForeColor|ControlText]',
        UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|385][LocationY|25][SizeHeight|25][SizeWidth|130][ForeColor|ControlText]'
    WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingPlanDate';
    PRINT N'>> 参数 PlanDate 已对齐';
END;

-- 5.3 LineCount：解析行数（只读）
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingLineCount')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @oid, N'ToolingLineCount', N'C', N'02',
        0, 0, N'', N'', 1, 0,
        N'', 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[Font|微软雅黑, 9pt][ForeColor|ControlText]', N'[Font|微软雅黑, 9pt][LocationX|530][LocationY|25][SizeHeight|25][SizeWidth|90][ForeColor|ControlText]', N'', N'', GETDATE()
    );
    PRINT N'>> 新增参数 LineCount';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET DataType = N'C', IsGrid = 0, IsHidden = 0, IsReadOnly = 1, ControlLine = 0,
        ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
        IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
        IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0, MustValueLessThan = 0,
        MustLengthMoreThan = 0, MustLengthLessThan = 0, MustIncludedChar = N'',
        RegularExpression = N'', AccessCode = N'', DefaultValue = N'', DefaultChart = N'',
        UIStyleLabel = N'[Font|微软雅黑, 9pt][ForeColor|ControlText]',
        UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|530][LocationY|25][SizeHeight|25][SizeWidth|90][ForeColor|ControlText]'
    WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingLineCount';
    PRINT N'>> 参数 LineCount 已对齐';
END;

-- 5.4 XmlData：Excel 解析结果 XML（隐藏中转）
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'XmlData')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @oid, N'XmlData', N'C', N'03',
        0, 0, N'', N'', 1, 1,
        N'', 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'', N'', N'', N'', GETDATE()
    );
    PRINT N'>> 新增参数 XmlData（隐藏）';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET DataType = N'C', IsGrid = 0, IsHidden = 1, IsReadOnly = 1, ControlLine = 0,
        ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
        IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
        IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0, MustValueLessThan = 0,
        MustLengthMoreThan = 0, MustLengthLessThan = 0, MustIncludedChar = N'',
        RegularExpression = N'', AccessCode = N'', DefaultValue = N'', DefaultChart = N'',
        UIStyleLabel = N'', UIStyleControl = N''
    WHERE MESTxnObjectId = @oid AND TxnParameterName = N'XmlData';
    PRINT N'>> 参数 XmlData 已对齐';
END;

-- 5.5 ToolingPrepGrid：主网格（按工具类型汇总）ControlLine=13
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingPrepGrid')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @oid, N'ToolingPrepGrid', N'C', N'04',
        0, 13, N'', N'', 0, 0,
        N'', 0, 0, 1, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[Font|微软雅黑, 9pt][ForeColor|ControlText]', N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|90][SizeHeight|230][SizeWidth|861][ForeColor|ControlText]', N'', N'', GETDATE()
    );
    PRINT N'>> 新增网格 ToolingPrepGrid';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET DataType = N'C', IsGrid = 1, IsHidden = 0, IsReadOnly = 0, ControlLine = 13,
        ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
        IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
        IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0, MustValueLessThan = 0,
        MustLengthMoreThan = 0, MustLengthLessThan = 0, MustIncludedChar = N'',
        RegularExpression = N'', AccessCode = N'', DefaultValue = N'', DefaultChart = N'',
        UIStyleLabel = N'[Font|微软雅黑, 9pt][ForeColor|ControlText]',
        UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|90][SizeHeight|230][SizeWidth|861][ForeColor|ControlText]'
    WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingPrepGrid';
    PRINT N'>> 网格 ToolingPrepGrid 已对齐';
END;

-- 5.6 ToolingDiffGrid：副网格（品号明细 + 未挂组合）ControlLine=13
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingDiffGrid')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @oid, N'ToolingDiffGrid', N'C', N'05',
        0, 13, N'', N'', 0, 0,
        N'', 0, 0, 1, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[Font|微软雅黑, 9pt][ForeColor|ControlText]', N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|330][SizeHeight|230][SizeWidth|861][ForeColor|ControlText]', N'', N'', GETDATE()
    );
    PRINT N'>> 新增网格 ToolingDiffGrid';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET DataType = N'C', IsGrid = 1, IsHidden = 0, IsReadOnly = 0, ControlLine = 13,
        ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
        IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
        IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0, MustValueLessThan = 0,
        MustLengthMoreThan = 0, MustLengthLessThan = 0, MustIncludedChar = N'',
        RegularExpression = N'', AccessCode = N'', DefaultValue = N'', DefaultChart = N'',
        UIStyleLabel = N'[Font|微软雅黑, 9pt][ForeColor|ControlText]',
        UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|330][SizeHeight|230][SizeWidth|861][ForeColor|ControlText]'
    WHERE MESTxnObjectId = @oid AND TxnParameterName = N'ToolingDiffGrid';
    PRINT N'>> 网格 ToolingDiffGrid 已对齐';
END;

-- ================= Step 6：方法行（写全 27 列，不留 NULL） =================
DECLARE @mid CHAR(12);

-- 6.1 SelectFile：选择 Excel
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'ToolingSelectFile')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid, @oid, N'ToolingSelectFile', N'01',
        N'', N'', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[LocationX|640][LocationY|22][SizeWidth|90][SizeHeight|28]',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 新增方法 SelectFile';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET SQLDoTxn = N'', TxnParameter = N'', IsHidden = 0, RefreshGridParameter = N'',
        IsBeforeRunningConfirm = 0, IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
        PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
        IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N'',
        UIStyle = N'[LocationX|640][LocationY|22][SizeWidth|90][SizeHeight|28]'
    WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'ToolingSelectFile';
    PRINT N'>> 方法 SelectFile 已对齐';
END;

-- 6.2 ImportPlan：导入并核对
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'ImportPlan')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid, @oid, N'ImportPlan', N'02',
        N'', N'', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[LocationX|740][LocationY|22][SizeWidth|120][SizeHeight|28]',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 新增方法 ImportPlan';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET SQLDoTxn = N'', TxnParameter = N'', IsHidden = 0, RefreshGridParameter = N'',
        IsBeforeRunningConfirm = 0, IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
        PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
        IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N'',
        UIStyle = N'[LocationX|740][LocationY|22][SizeWidth|120][SizeHeight|28]'
    WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'ImportPlan';
    PRINT N'>> 方法 ImportPlan 已对齐';
END;

-- 6.3 CheckOnly：仅核对（不重新导入）
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'CheckOnly')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid, @oid, N'CheckOnly', N'03',
        N'', N'', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[LocationX|870][LocationY|22][SizeWidth|90][SizeHeight|28]',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 新增方法 CheckOnly';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET SQLDoTxn = N'', TxnParameter = N'', IsHidden = 0, RefreshGridParameter = N'',
        IsBeforeRunningConfirm = 0, IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
        PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
        IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N'',
        UIStyle = N'[LocationX|870][LocationY|22][SizeWidth|90][SizeHeight|28]'
    WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'CheckOnly';
    PRINT N'>> 方法 CheckOnly 已对齐';
END;

-- ================= Step 7：SysText 文案 =================
DECLARE @TextRows TABLE (ModuleName NVARCHAR(200), Text2 NVARCHAR(400));
INSERT INTO @TextRows (ModuleName, Text2) VALUES
 (N'ToolingPrepCheck',      N'工装准备情况核对'),
 (N'ToolingFileUrl',        N'Excel文件路径'),
 (N'ToolingPlanDate',       N'计划日期'),
 (N'ToolingLineCount',      N'解析行数'),
 (N'ToolingPrepGrid',       N'工装准备情况（按工具类型汇总）'),
 (N'ToolingDiffGrid',       N'明细与漏维护'),
 (N'ToolingSelectFile',     N'选择Excel'),
 (N'ImportPlan',            N'导入并核对'),
 (N'CheckOnly',             N'仅核对'),
 (N'RowType',               N'行类型'),
 (N'ToolTypeName',          N'工具类型'),
 (N'PlanModelCnt',          N'涉及品号数'),
 (N'AvailableQty',          N'现有可用'),
 (N'ShortageQty',           N'缺口'),
 (N'IsSatisfied',           N'是否满足'),
 (N'IssueDesc',             N'备注');

DECLARE @mname NVARCHAR(200), @mtext NVARCHAR(400);
DECLARE text_cur CURSOR LOCAL FAST_FORWARD FOR SELECT ModuleName, Text2 FROM @TextRows;
OPEN text_cur;
FETCH NEXT FROM text_cur INTO @mname, @mtext;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextOwner = N'[Public Text]' AND TextModule = @mname)
    BEGIN
        /* 已有文案：只补空缺，绝不覆盖别人的翻译 */
        UPDATE dbo.SysText
        SET Text1 = ISNULL(NULLIF(Text1, N''), @mname),
            Text2 = ISNULL(NULLIF(Text2, N''), @mtext)
        WHERE TextOwner = N'[Public Text]' AND TextModule = @mname
          AND (ISNULL(Text1, N'') = N'' OR ISNULL(Text2, N'') = N'');
    END
    ELSE
    BEGIN
        /* 新增：自己生成主键
           ⚠️ 不能用 SysTextSaveModuleValue：它内部取号的序列落后于实际数据，
              会撞上已有行的主键（2026-12-04 实测：STX10000D9O9 已被需求8 的文案占用） */
        INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2,
         Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
        VALUES
        (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', @mname, N'',
         @mname, @mtext, N'', N'', N'', N'', N'', N'', GETDATE(), 0);
    END;
    FETCH NEXT FROM text_cur INTO @mname, @mtext;
END;
CLOSE text_cur;
DEALLOCATE text_cur;
PRINT N'[Step7] 字段/按钮文案已加（已有翻译不覆盖）';

-- ================= Step 8：自检 =================
SELECT 'object' AS Item, RTRIM(MESTxnObjectId) AS Name, RTRIM(MESTxnObjectName) AS ObjName,
       MESTxnObjectType AS ObjType, ColumnCount AS ColCnt, FieldWidth AS FW, FieldSpace AS FS
FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck';

SELECT 'parameter' AS Item, RTRIM(TxnParameterName) AS Name, DataType AS DType,
       RTRIM(ParameterSequence) AS Seq, IsGrid AS GridFlag, IsHidden AS HiddenFlag,
       ControlLine AS CtrlLine
FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck')
ORDER BY ParameterSequence;

SELECT 'parameter_null' AS Item, RTRIM(TxnParameterName) AS Name,
       CASE WHEN MESTxnObjectId IS NULL OR TxnParameterName IS NULL OR DataType IS NULL
                 OR ParameterSequence IS NULL OR IsValueListUsage IS NULL OR ControlLine IS NULL
                 OR ValueList IS NULL OR LinkToValueListParameter IS NULL OR IsReadOnly IS NULL
                 OR IsHidden IS NULL OR HiddenCondition IS NULL OR IsPicture IS NULL
                 OR IsSplitLine IS NULL OR IsGrid IS NULL OR IsShowTime IS NULL
                 OR IsOpenFile IS NULL OR IsSaveValueToLocal IS NULL OR IsMustInput IS NULL
                 OR IsMustBeUpper IS NULL OR IsValidation IS NULL OR MustValueMoreThan IS NULL
                 OR MustValueLessThan IS NULL OR MustLengthMoreThan IS NULL
                 OR MustLengthLessThan IS NULL OR MustIncludedChar IS NULL
                 OR RegularExpression IS NULL OR AccessCode IS NULL
                 OR UIStyleLabel IS NULL OR UIStyleControl IS NULL
                 OR DefaultValue IS NULL OR DefaultChart IS NULL
            THEN N'仍有NULL' ELSE N'ok' END AS NullCheck
FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck');

SELECT 'method' AS Item, RTRIM(MESTxnObjectMethodName) AS Name, RTRIM(MethodSequence) AS Seq,
       IsHidden AS HiddenFlag, RTRIM(ISNULL(SQLDoTxn, N'(空)')) AS DoTxn
FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck')
ORDER BY MethodSequence;

SELECT 'method_null' AS Item, RTRIM(MESTxnObjectMethodName) AS Name,
       CASE WHEN SQLDoTxn IS NULL OR TxnParameter IS NULL OR IsHidden IS NULL
                 OR RefreshGridParameter IS NULL OR IsBeforeRunningConfirm IS NULL
                 OR IsResetWhenDone IS NULL OR IsAutoRunWhenTabActive IS NULL
                 OR IsPlaySound IS NULL OR PromptMessage IS NULL OR AccessCode IS NULL
                 OR LabelFileSP IS NULL OR LabelFileName IS NULL OR IsPreview IS NULL
                 OR IsShowDataSetWindow IS NULL OR ButtonPicture IS NULL OR UIStyle IS NULL
            THEN N'仍有NULL' ELSE N'ok' END AS NullCheck
FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck');

SELECT 'plugin' AS Item, RTRIM(PluginCommand) AS Cmd, RTRIM(PluginName) AS PName,
       RTRIM(ISNULL(PluginFileName, N'')) AS PluginFile, RTRIM(ISNULL(PluginParameter, N'')) AS PParam
FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'TPCK';
GO
