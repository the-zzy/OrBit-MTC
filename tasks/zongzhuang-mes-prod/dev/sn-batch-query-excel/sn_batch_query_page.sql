/* ============================================================
 * 需求3：SN 批量查询 MES 并回填 Excel —— 静态事务对象页面件
 * 库：总装 MES 正式（OrBitXIZC @ 172.16.8.31 / MTCS8030）
 *
 * 对象名 SnBatchQuery；插件命令 SNBQ
 * 组成：SysParameter → SysPlugIn → MESTxnObject → MESTxnObjectParameter
 *       → MESTxnObjectMethod → SysText →（单独 UPDATE）ObjectScript / UIStyle
 *
 * 幂等：先查在不在，在则 UPDATE 对齐，不在才 INSERT。
 * 红线：新增行逐列写全，不留 NULL（客户端按固定结构读，NULL 会让控件初始化崩）。
 * 依赖：dbo.SnBatchQueryDoMethod 与 dbo.SnBatchQuery_SiteList 必须先建好。
 * ============================================================ */

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

/* ---------- 前置校验：过程必须先在库里 ---------- */
IF OBJECT_ID(N'dbo.SnBatchQueryDoMethod', N'P') IS NULL
BEGIN
    RAISERROR(N'库内没有过程 SnBatchQueryDoMethod，请先执行 SnBatchQueryDoMethod.sql', 16, 1);
    RETURN;
END;

IF OBJECT_ID(N'dbo.SnBatchQuery_SiteList', N'P') IS NULL
BEGIN
    RAISERROR(N'库内没有过程 SnBatchQuery_SiteList，请先执行 SnBatchQueryDoMethod.sql', 16, 1);
    RETURN;
END;

/* ============================================================
 * Step 1：SysParameter 参数映射
 * ============================================================ */
DECLARE @ParameterName NVARCHAR(200) = N'[MESTXN:SnBatchQuery][N]';
DECLARE @ObjectName    NVARCHAR(200) = N'SnBatchQuery';
DECLARE @PluginDesc    NVARCHAR(200) = N'SN批量查询MES并回填Excel';
DECLARE @NewCommand    NVARCHAR(5)   = N'SNBQ';
DECLARE @ParameterId   NVARCHAR(12);

SELECT @ParameterId = ParameterId FROM dbo.SysParameter WITH(NOLOCK)
WHERE ParameterName = @ParameterName;

IF @ParameterId IS NULL
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysParameter', @PKID = @ParameterId OUTPUT;

    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterDescription, ParameterValue, ParameterValueEx, Protected)
    VALUES
        (@ParameterId, @ParameterName, @PluginDesc, @ObjectName, N'', 0);

    PRINT N'[Step1] SysParameter 已创建：' + @ParameterName;
END
ELSE
BEGIN
    UPDATE dbo.SysParameter
    SET    ParameterDescription = @PluginDesc,
           ParameterValue = @ObjectName
    WHERE  ParameterId = @ParameterId;
    PRINT N'[Step1] SysParameter 已存在，定义已对齐';
END;

/* ============================================================
 * Step 1b：SysParameter 站点清单
 * 过程按这个参数决定查哪几个站点，缺省（参数不存在）只查本库深圳。
 * 默认只开本库（深圳）；正式环境确认要走跨库后，把值改成 '深圳,越南,墨西哥'
 * ============================================================ */
DECLARE @SiteParamName NVARCHAR(200) = N'[SN Batch Query Sites]';
DECLARE @SiteParamId   NVARCHAR(12);

SELECT @SiteParamId = ParameterId FROM dbo.SysParameter WITH(NOLOCK)
WHERE ParameterName = @SiteParamName;

IF @SiteParamId IS NULL
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysParameter', @PKID = @SiteParamId OUTPUT;

    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterDescription, ParameterValue, ParameterValueEx, Protected)
    VALUES
        (@SiteParamId, @SiteParamName, N'SN批量查询要查的站点（深圳,越南,墨西哥）；默认只开本库', N'深圳', N'', 0);

    PRINT N'[Step1b] SysParameter 站点清单已创建：深圳（跨库需改为 深圳,越南,墨西哥）';
END
ELSE
BEGIN
    UPDATE dbo.SysParameter
    SET    ParameterDescription = N'SN批量查询要查的站点（深圳,越南,墨西哥）'
    WHERE  ParameterId = @SiteParamId;
    PRINT N'[Step1b] SysParameter 站点清单已存在，描述已对齐（值保持现值）';
END;

/* ============================================================
 * Step 2：SysPlugIn 插件行
 * ============================================================ */
IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginParameter = @ParameterName)
BEGIN
    UPDATE dbo.SysPlugIn
    SET    PluginName = @PluginDesc,
           PluginType = N'1',
           PluginFileName = N'PluginMESStaticTxn.dll',
           PluginParameter = @ParameterName,
           IsActivity = 1,
           IsHidden = 0
    WHERE  PluginParameter = @ParameterName;
    PRINT N'[Step2] 插件已存在，定义已对齐';
END
ELSE
BEGIN
    IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = @NewCommand)
    BEGIN
        RAISERROR(N'插件命令 %s 已被占用，换一个未占用的命令', 16, 1, @NewCommand);
        RETURN;
    END;

    DECLARE @PluginId NVARCHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysPlugIn', @PKID = @PluginId OUTPUT;

    INSERT INTO dbo.SysPlugIn
        (PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
         PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
         WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen, IsMESTxnOldStyle,
         IsMESTxnTitleHidden, MESTxnCustomerLogo, MESTxnCustomerBanner)
    VALUES
        (@PluginId, @NewCommand, @PluginDesc, N'', N'1', N'PluginMESStaticTxn.dll',
         N'', N'', @ParameterName, N'', 1, 0, 0,
         N'', 0, GETDATE(), 0, 0, 0, N'', N'');

    PRINT N'[Step2] 插件已新建：' + @NewCommand;
END;

/* ============================================================
 * Step 3：MESTxnObject 对象体
 * ============================================================ */
DECLARE @oid CHAR(12);

SELECT @oid = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;

IF ISNULL(@oid, '') = ''
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObject', @PKID = @oid OUTPUT;

    INSERT INTO dbo.MESTxnObject
        (MESTxnObjectId, MESTxnObjectName, MESTxnObjectDesc, IsActivity, MESTxnObjectType,
         ColumnCount, FieldWidth, FieldSpace, IsThirdDllUsage, ThirdDllFileName,
         DTxnSubmitParameter, DTxnSubmitTxn, IsDefaultMESTxn, IsStaticRun, IsUserUI,
         IsRunObjectScript, UIStyle, BackgroundPicture, AutoRefreshSec, AccessCode,
         MessageBoxLine, ObjectScript, ScriptImportDll, CreateDate, SOPGroupId)
    VALUES
        (@oid, @ObjectName, @PluginDesc, 1, '50',
         4, 200, 20, 0, N'',
         N'', N'', 0, 1, 1,
         1, N'[BackColor|White]', N'', 0, N'',
         4, N'', N'Microsoft.Office.Interop.Excel.dll', GETDATE(), N'');

    PRINT N'[Step3] 事务对象已新建：' + @ObjectName;
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObject
    SET    MESTxnObjectDesc = @PluginDesc,
           MESTxnObjectType = '50',
           ColumnCount = 4, FieldWidth = 200, FieldSpace = 20,
           IsActivity = 1, IsStaticRun = 1, IsUserUI = 1, IsRunObjectScript = 1,
           ScriptImportDll = N'Microsoft.Office.Interop.Excel.dll',
           UIStyle = N'[BackColor|White]'
    WHERE  MESTxnObjectId = @oid;
    PRINT N'[Step3] 事务对象已存在，定义已对齐';
END;

/* ============================================================
 * Step 4：MESTxnObjectParameter 参数与网格（33 列全写）
 * ============================================================ */

/* 4.1 ExcelPath：显示选中的 Excel 路径（只读） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchExcelPath')
BEGIN
    DECLARE @pid1 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid1 OUTPUT;

    INSERT INTO dbo.MESTxnObjectParameter
        (MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
         IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
         HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
         IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
         MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
         UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate)
    VALUES
        (@pid1, @oid, N'SnBatchExcelPath', N'C', N'01',
         0, 0, N'', N'', 1, 0,
         N'', 0, 0, 0, 0, 0, 0,
         0, 0, 0, 0, 0,
         0, 0, N'', N'', N'',
         N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|5]',
         N'[Font|微软雅黑, 9pt][LocationX|5][LocationY|22][SizeHeight|25][SizeWidth|430][ForeColor|ControlText]',
         N'', N'', GETDATE());

    PRINT N'[Step4.1] 参数 ExcelPath 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET    DataType = N'C', ParameterSequence = N'01', IsGrid = 0, IsHidden = 0, IsReadOnly = 1,
           ControlLine = 0, ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
           IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
           IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0,
           MustValueLessThan = 0, MustLengthMoreThan = 0, MustLengthLessThan = 0,
           MustIncludedChar = N'', RegularExpression = N'', AccessCode = N'',
           DefaultValue = N'', DefaultChart = N'',
           UIStyleLabel = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|5]',
           UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|5][LocationY|22][SizeHeight|25][SizeWidth|430][ForeColor|ControlText]'
    WHERE  MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchExcelPath';
    PRINT N'[Step4.1] 参数 ExcelPath 已存在，定义已对齐';
END;

/* 4.2 SnList：待查 SN 清单（隐藏，客户端脚本写入，传给过程） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchSnList')
BEGIN
    DECLARE @pid2 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid2 OUTPUT;

    INSERT INTO dbo.MESTxnObjectParameter
        (MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
         IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
         HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
         IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
         MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
         UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate)
    VALUES
        (@pid2, @oid, N'SnBatchSnList', N'C', N'02',
         0, 0, N'', N'', 1, 1,
         N'', 0, 0, 0, 0, 0, 0,
         0, 0, 0, 0, 0,
         0, 0, N'', N'', N'',
         N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|5]',
         N'[Font|微软雅黑, 9pt][LocationX|5][LocationY|22][SizeHeight|25][SizeWidth|430][ForeColor|ControlText]',
         N'', N'', GETDATE());

    PRINT N'[Step4.2] 参数 SnList 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET    DataType = N'C', ParameterSequence = N'02', IsGrid = 0, IsHidden = 1, IsReadOnly = 1,
           ControlLine = 0, ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
           IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
           IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0,
           MustValueLessThan = 0, MustLengthMoreThan = 0, MustLengthLessThan = 0,
           MustIncludedChar = N'', RegularExpression = N'', AccessCode = N'',
           DefaultValue = N'', DefaultChart = N''
    WHERE  MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchSnList';
    PRINT N'[Step4.2] 参数 SnList 已存在，定义已对齐';
END;

/* 4.3 SiteFilter：站点选择（下拉，值列表 SnBatchQuery_SiteList） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchSiteFilter')
BEGIN
    DECLARE @pid3 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid3 OUTPUT;

    INSERT INTO dbo.MESTxnObjectParameter
        (MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
         IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
         HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
         IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
         MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
         UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate)
    VALUES
        (@pid3, @oid, N'SnBatchSiteFilter', N'C', N'03',
         1, 0, N'SnBatchQuery_SiteList', N'', 0, 0,
         N'', 0, 0, 0, 0, 0, 0,
         0, 0, 0, 0, 0,
         0, 0, N'', N'', N'',
         N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|450][LocationY|5]',
         N'[Font|微软雅黑, 9pt][LocationX|450][LocationY|22][SizeHeight|25][SizeWidth|200][ForeColor|ControlText]',
         N'ALL', N'', GETDATE());

    PRINT N'[Step4.3] 参数 SiteFilter 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET    DataType = N'C', ParameterSequence = N'03', IsGrid = 0, IsHidden = 0, IsReadOnly = 0,
           IsValueListUsage = 1, ControlLine = 0, ValueList = N'SnBatchQuery_SiteList',
           LinkToValueListParameter = N'', HiddenCondition = N'',
           IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
           IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0,
           MustValueLessThan = 0, MustLengthMoreThan = 0, MustLengthLessThan = 0,
           MustIncludedChar = N'', RegularExpression = N'', AccessCode = N'',
           DefaultValue = N'ALL', DefaultChart = N'',
           UIStyleLabel = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|450][LocationY|5]',
           UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|450][LocationY|22][SizeHeight|25][SizeWidth|200][ForeColor|ControlText]'
    WHERE  MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchSiteFilter';
    PRINT N'[Step4.3] 参数 SiteFilter 已存在，定义已对齐';
END;

/* 4.4 SnBatchResultList：查询结果网格（列名取过程结果集，全英文，表头走 SysText） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchResultList')
BEGIN
    DECLARE @pid4 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid4 OUTPUT;

    INSERT INTO dbo.MESTxnObjectParameter
        (MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
         IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
         HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
         IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
         MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
         UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate)
    VALUES
        (@pid4, @oid, N'SnBatchResultList', N'C', N'04',
         0, 10, N'', N'', 0, 0,
         N'', 0, 0, 1, 0, 0, 0,
         0, 0, 0, 0, 0,
         0, 0, N'', N'', N'',
         N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|8][LocationY|60]',
         N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|85][SizeHeight|400][SizeWidth|900][ForeColor|ControlText]',
         N'', N'', GETDATE());

    PRINT N'[Step4.4] 网格 SnBatchResultList 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET    DataType = N'C', ParameterSequence = N'04', IsGrid = 1, IsHidden = 0, IsReadOnly = 0,
           ControlLine = 10, ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
           IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
           IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0,
           MustValueLessThan = 0, MustLengthMoreThan = 0, MustLengthLessThan = 0,
           MustIncludedChar = N'', RegularExpression = N'', AccessCode = N'',
           DefaultValue = N'', DefaultChart = N'',
           UIStyleLabel = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|8][LocationY|60]',
           UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|85][SizeHeight|400][SizeWidth|900][ForeColor|ControlText]'
    WHERE  MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchResultList';
    PRINT N'[Step4.4] 网格 SnBatchResultList 已存在，定义已对齐';
END;

/* 4.5 SnColIndex：SN 列在原 Excel 里的列号（隐藏，客户端脚本写，供导出用） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchColIndex')
BEGIN
    DECLARE @pid5 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid5 OUTPUT;

    INSERT INTO dbo.MESTxnObjectParameter
        (MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
         IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
         HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
         IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
         MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
         UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate)
    VALUES
        (@pid5, @oid, N'SnBatchColIndex', N'C', N'05',
         0, 0, N'', N'', 1, 1,
         N'', 0, 0, 0, 0, 0, 0,
         0, 0, 0, 0, 0,
         0, 0, N'', N'', N'',
         N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|5]',
         N'[Font|微软雅黑, 9pt][LocationX|5][LocationY|22][SizeHeight|25][SizeWidth|430][ForeColor|ControlText]',
         N'0', N'', GETDATE());

    PRINT N'[Step4.5] 参数 SnColIndex 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET    DataType = N'C', ParameterSequence = N'05', IsGrid = 0, IsHidden = 1, IsReadOnly = 1,
           ControlLine = 0, ValueList = N'', LinkToValueListParameter = N'', HiddenCondition = N'',
           IsPicture = 0, IsSplitLine = 0, IsShowTime = 0, IsOpenFile = 0, IsSaveValueToLocal = 0,
           IsMustInput = 0, IsMustBeUpper = 0, IsValidation = 0, MustValueMoreThan = 0,
           MustValueLessThan = 0, MustLengthMoreThan = 0, MustLengthLessThan = 0,
           MustIncludedChar = N'', RegularExpression = N'', AccessCode = N'',
           DefaultValue = N'0', DefaultChart = N''
    WHERE  MESTxnObjectId = @oid AND TxnParameterName = N'SnBatchColIndex';
    PRINT N'[Step4.5] 参数 SnColIndex 已存在，定义已对齐';
END;

/* ============================================================
 * Step 5：MESTxnObjectMethod 方法与按钮（27 列全写）
 * ============================================================ */

/* 5.1 SelectExcel：选择 Excel（可见按钮，逻辑在客户端脚本，SQLDoTxn 留空） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchSelectExcel')
BEGIN
    DECLARE @mid1 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid1 OUTPUT;

    INSERT INTO dbo.MESTxnObjectMethod
        (MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
         SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
         IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
         PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
         LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
         IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter)
    VALUES
        (@mid1, @oid, N'SnBatchSelectExcel', N'10',
         N'', N'', 0, N'',
         0, 0, 0, 0,
         N'', N'', 1, 0, 0,
         N'', N'', 0, N'LPT1:', N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|5][LocationY|115][SizeHeight|23][SizeWidth|120][ForeColor|ControlText]',
         0, 0, N'', GETDATE(), N'');

    PRINT N'[Step5.1] 方法 SelectExcel 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    MethodSequence = N'10', SQLDoTxn = N'', TxnParameter = N'', IsHidden = 0,
           RefreshGridParameter = N'', IsBeforeRunningConfirm = 0, IsResetWhenDone = 0,
           IsAutoRunWhenTabActive = 0, IsPlaySound = 0, PromptMessage = N'', AccessCode = N'',
           LabelFileSP = N'', LabelFileName = N'', IsPreview = 0, IsShowDataSetWindow = 0,
           ButtonPicture = N'',
           UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|5][LocationY|115][SizeHeight|23][SizeWidth|120][ForeColor|ControlText]'
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchSelectExcel';
    PRINT N'[Step5.1] 方法 SelectExcel 已存在，定义已对齐';
END;

/* 5.2 RunQuery：批量查询（可见按钮，走存储过程，刷 SnBatchResultList 网格） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchRunQuery')
BEGIN
    DECLARE @mid2 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid2 OUTPUT;

    INSERT INTO dbo.MESTxnObjectMethod
        (MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
         SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
         IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
         PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
         LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
         IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter)
    VALUES
        (@mid2, @oid, N'SnBatchRunQuery', N'11',
         N'SnBatchQueryDoMethod', N'SnBatchSnList,SnBatchSiteFilter', 0, N'SnBatchResultList',
         0, 0, 0, 0,
         N'', N'', 1, 0, 0,
         N'', N'', 0, N'LPT1:', N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|135][LocationY|115][SizeHeight|23][SizeWidth|120][ForeColor|ControlText]',
         0, 0, N'', GETDATE(), N'');

    PRINT N'[Step5.2] 方法 RunQuery 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    MethodSequence = N'11', SQLDoTxn = N'SnBatchQueryDoMethod',
           TxnParameter = N'SnBatchSnList,SnBatchSiteFilter', IsHidden = 0,
           RefreshGridParameter = N'SnBatchResultList', IsBeforeRunningConfirm = 0,
           IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
           PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
           IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N'',
           UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|135][LocationY|115][SizeHeight|23][SizeWidth|120][ForeColor|ControlText]'
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchRunQuery';
    PRINT N'[Step5.2] 方法 RunQuery 已存在，定义已对齐';
END;

/* 5.3 ExportExcel：导出回填 Excel（可见按钮，逻辑在客户端脚本） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchExportExcel')
BEGIN
    DECLARE @mid3 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid3 OUTPUT;

    INSERT INTO dbo.MESTxnObjectMethod
        (MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
         SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
         IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
         PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
         LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
         IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter)
    VALUES
        (@mid3, @oid, N'SnBatchExportExcel', N'12',
         N'', N'', 0, N'',
         0, 0, 0, 0,
         N'', N'', 1, 0, 0,
         N'', N'', 0, N'LPT1:', N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|265][LocationY|115][SizeHeight|23][SizeWidth|120][ForeColor|ControlText]',
         0, 0, N'', GETDATE(), N'');

    PRINT N'[Step5.3] 方法 ExportExcel 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    MethodSequence = N'12', SQLDoTxn = N'', TxnParameter = N'', IsHidden = 0,
           RefreshGridParameter = N'', IsBeforeRunningConfirm = 0, IsResetWhenDone = 0,
           IsAutoRunWhenTabActive = 0, IsPlaySound = 0, PromptMessage = N'', AccessCode = N'',
           LabelFileSP = N'', LabelFileName = N'', IsPreview = 0, IsShowDataSetWindow = 0,
           ButtonPicture = N'',
           UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|265][LocationY|115][SizeHeight|23][SizeWidth|120][ForeColor|ControlText]'
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchExportExcel';
    PRINT N'[Step5.3] 方法 ExportExcel 已存在，定义已对齐';
END;

/* 5.4 ClearQuery：清空网格（隐藏方法；过程按 @I_Sender 含 CLEAR 走清空分支） */
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchClearQuery')
BEGIN
    DECLARE @mid4 CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid4 OUTPUT;

    INSERT INTO dbo.MESTxnObjectMethod
        (MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
         SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
         IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
         PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
         LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
         IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter)
    VALUES
        (@mid4, @oid, N'SnBatchClearQuery', N'13',
         N'SnBatchQueryDoMethod', N'SnBatchSnList,SnBatchSiteFilter', 1, N'SnBatchResultList',
         0, 0, 0, 0,
         N'', N'', 1, 0, 0,
         N'', N'', 0, N'LPT1:', N'',
         0, 0, N'', GETDATE(), N'');

    PRINT N'[Step5.4] 方法 ClearQuery 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    MethodSequence = N'13', SQLDoTxn = N'SnBatchQueryDoMethod',
           TxnParameter = N'SnBatchSnList,SnBatchSiteFilter', IsHidden = 1,
           RefreshGridParameter = N'SnBatchResultList', IsBeforeRunningConfirm = 0,
           IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
           PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
           IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N'', UIStyle = N''
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SnBatchClearQuery';
    PRINT N'[Step5.4] 方法 ClearQuery 已存在，定义已对齐';
END;

/* ============================================================
 * Step 6：SysText 文案
 * 该过程内部把空串转 NULL，Text3-Text8 为 NULL 属正常，不补。
 * 已有 TextModule 走 UPDATE 分支，会保留原来有值的字段。
 * ============================================================ */
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchQuery',        @Text1 = N'SnBatchQuery',        @Text2 = N'SN批量查询MES并回填Excel';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchExcelPath',           @Text1 = N'SnBatchExcelPath',           @Text2 = N'Excel文件路径';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchSnList',              @Text1 = N'SnBatchSnList',              @Text2 = N'SN清单';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchSiteFilter',          @Text1 = N'SnBatchSiteFilter',          @Text2 = N'查询站点';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchResultList',   @Text1 = N'SnBatchResultList',   @Text2 = N'查询结果';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchSelectExcel',         @Text1 = N'SnBatchSelectExcel',         @Text2 = N'选择Excel';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchRunQuery',            @Text1 = N'SnBatchRunQuery',            @Text2 = N'批量查询';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchExportExcel',         @Text1 = N'SnBatchExportExcel',         @Text2 = N'导出回填Excel';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchClearQuery',          @Text1 = N'SnBatchClearQuery',          @Text2 = N'清空';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchColIndex',          @Text1 = N'SnBatchColIndex',          @Text2 = N'SN列号';

/* 网格结果集列名的中文表头（结果集列名全英文） */
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchSN',           @Text1 = N'SnBatchSN',           @Text2 = N'SN';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchOrderNo',      @Text1 = N'SnBatchOrderNo',      @Text2 = N'订单号';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchOrderQty',     @Text1 = N'SnBatchOrderQty',     @Text2 = N'订单数量';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchLine',         @Text1 = N'SnBatchLine',         @Text2 = N'生产线体';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchTime',         @Text1 = N'SnBatchTime',         @Text2 = N'生产时间';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchSite',         @Text1 = N'SnBatchSite',         @Text2 = N'站点';
EXEC dbo.SysTextSaveModuleValue @TextModule = N'SnBatchStatus',       @Text1 = N'SnBatchStatus',       @Text2 = N'状态';

PRINT N'[Step6] SysText 文案已保存';

/* ============================================================
 * Step 7：ObjectScript 与 UIStyle 单独 UPDATE
 * 脚本源码见同目录 ObjectScript.cs，交付时用该文件内容替换下面的 N'' 占位。
 * 服务端没有脚本编译校验，必须客户端登入后编译。
 * ============================================================ */
UPDATE dbo.MESTxnObject
SET    ObjectScript = N'/* 见交付目录 ObjectScript.cs */',
       UIStyle = N'[BackColor|White]'
WHERE  MESTxnObjectId = @oid;

PRINT N'[Step7] ObjectScript / UIStyle 已更新（脚本源码需用 ObjectScript.cs 替换）';
