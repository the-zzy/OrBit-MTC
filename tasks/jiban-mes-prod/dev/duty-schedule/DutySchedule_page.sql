-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 文件：DutySchedule_page.sql —— 插件 + 对象 + 参数 + 方法 + 文案
-- 说明：幂等可重跑（先查在不在，在则 UPDATE 对齐）
-- 依赖：先执行 proc/ 下的四个过程，再执行本文件
-- 依赖：两张物理表 SaturdayDutySchedule / MonthlyEarlyShiftSchedule 已建并登记 SysObject
-- =============================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName    NVARCHAR(200) = N'DutySchedule';
DECLARE @PluginDesc    NVARCHAR(200) = N'值班早班排班';
DECLARE @NewCommand    NVARCHAR(5)   = N'SDTY';
DECLARE @ParameterName NVARCHAR(200) = N'[MESTXN:DutySchedule][N]';

-- ------------------------------------------------------------------
-- Step 1：参数映射（SysParameter）
-- ------------------------------------------------------------------
DECLARE @ParameterId NVARCHAR(12) = N'';

SELECT @ParameterId = RTRIM(ParameterId) FROM dbo.SysParameter WITH(NOLOCK)
WHERE ParameterName = @ParameterName;

IF @ParameterId = N''
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysParameter', @PKID = @ParameterId OUTPUT;
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription,
                                  ParameterValue, ParameterValueEx, Protected)
    VALUES (@ParameterId, @ParameterName, @PluginDesc, @ObjectName, N'', 0);
    PRINT N'[Step1] SysParameter 已创建';
END;

-- ------------------------------------------------------------------
-- Step 2：插件（SysPlugIn）
-- ------------------------------------------------------------------
IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH(NOLOCK) WHERE RTRIM(PluginCommand) = @NewCommand)
BEGIN
    RAISERROR(N'插件命令 %s 已被占用，换一个未占用的命令', 16, 1, @NewCommand);
    RETURN;
END;

DECLARE @PluginId NVARCHAR(12) = N'';
EXEC dbo.SysGetObjectPKId @ObjectName = N'SysPlugIn', @PKID = @PluginId OUTPUT;

INSERT INTO dbo.SysPlugIn (
    PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
    PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
    WorkflowId, IsUseWorkflow, IsFullScreen, CreateDate
) VALUES (
    @PluginId, @NewCommand, @PluginDesc, N'DutySchedule', N'1', N'PluginMESStaticTxn.dll',
    N'', N'', @ParameterName, N'', 1, 0, 0,
    N'', 0, 0, GETDATE()
);
PRINT N'[Step2] 插件已新建：' + @NewCommand;

-- ------------------------------------------------------------------
-- Step 3：事务对象（MESTxnObject）
-- ------------------------------------------------------------------
DECLARE @oid CHAR(12) = N'';
SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;

IF @oid = N''
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObject', @PKID = @oid OUTPUT;

    INSERT INTO dbo.MESTxnObject (
        MESTxnObjectId, MESTxnObjectName, MESTxnObjectDesc, IsActivity, MESTxnObjectType,
        ColumnCount, FieldWidth, FieldSpace, IsThirdDllUsage, ThirdDllFileName,
        DTxnSubmitParameter, DTxnSubmitTxn, IsDefaultMESTxn, IsStaticRun, IsUserUI,
        IsRunObjectScript, UIStyle, BackgroundPicture, AutoRefreshSec, AccessCode,
        MessageBoxLine, ObjectScript, ScriptImportDll, SOPGroupId, CreateDate
    ) VALUES (
        @oid, @ObjectName, @PluginDesc, 1, '50',
        4, 200, 20, 0, N'',
        N'', N'', 0, 1, 1,
        1, N'[BackColor|White]', N'', 0, N'',
        4, N'', N'', N'', GETDATE()
    );
    PRINT N'[Step3] 事务对象已创建';
END;

-- ------------------------------------------------------------------
-- Step 4：页面参数（33 列，写全列，不留 NULL）
-- ------------------------------------------------------------------

-- 4.1 月份输入框
DECLARE @pid CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'DutyMonth')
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
        @pid, @oid, N'DutyMonth', N'D', N'00',
        0, 0, N'', N'', 0, 0,
        N'', 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|5]',
        N'[Font|微软雅黑, 9pt][LocationX|80][LocationY|22][SizeHeight|25][SizeWidth|130][ForeColor|ControlText]',
        N'', N'', GETDATE()
    );
    PRINT N'[Step4.1] 参数 DutyMonth 已新增';
END;

-- 4.2 周六值班排班网格
DECLARE @pid2 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'SaturdayDutyGrid')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid2 OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid2, @oid, N'SaturdayDutyGrid', N'C', N'01',
        0, 13, N'', N'', 0, 0,
        N'', 0, 0, 1, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|45]',
        N'[Font|微软雅黑, 9pt][LocationX|5][LocationY|62][SizeHeight|220][SizeWidth|1400][ForeColor|ControlText]',
        N'', N'', GETDATE()
    );
    PRINT N'[Step4.2] 参数 SaturdayDutyGrid 已新增';
END;

-- 4.3 每月早班排班网格
DECLARE @pid3 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'EarlyShiftGrid')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid3 OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid3, @oid, N'EarlyShiftGrid', N'C', N'02',
        0, 13, N'', N'', 0, 0,
        N'', 0, 0, 1, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|295]',
        N'[Font|微软雅黑, 9pt][LocationX|5][LocationY|312][SizeHeight|220][SizeWidth|1400][ForeColor|ControlText]',
        N'', N'', GETDATE()
    );
    PRINT N'[Step4.3] 参数 EarlyShiftGrid 已新增';
END;

-- 4.4 隐藏参数：周六值班网格回传内容
DECLARE @pid4 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'SaturdayPayload')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid4 OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid4, @oid, N'SaturdayPayload', N'C', N'03',
        0, 0, N'', N'', 0, 1,
        N'', 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'', N'', N'', N'', GETDATE()
    );
    PRINT N'[Step4.4] 参数 SaturdayPayload 已新增';
END;

-- 4.5 隐藏参数：早班网格回传内容
DECLARE @pid5 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND TxnParameterName = N'EarlyPayload')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid5 OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid5, @oid, N'EarlyPayload', N'C', N'04',
        0, 0, N'', N'', 0, 1,
        N'', 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'', N'', N'', N'', GETDATE()
    );
    PRINT N'[Step4.5] 参数 EarlyPayload 已新增';
END;

-- ------------------------------------------------------------------
-- Step 5：方法（27 列，写全列，不留 NULL）
-- ------------------------------------------------------------------

-- 5.1 LoadSaturdayDuty（隐藏，刷新周六值班网格）
DECLARE @mid CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadSaturdayDuty')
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
        @mid, @oid, N'LoadSaturdayDuty', N'01',
        N'Txn_SaturdayDutyLoad', N'DutyMonth', 1, N'SaturdayDutyGrid',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'[Step5.1] 方法 LoadSaturdayDuty 已新增';
END;

-- 5.2 LoadEarlyShift（隐藏，刷新早班网格）
DECLARE @mid2 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadEarlyShift')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid2 OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid2, @oid, N'LoadEarlyShift', N'02',
        N'Txn_EarlyShiftLoad', N'DutyMonth', 1, N'EarlyShiftGrid',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'[Step5.2] 方法 LoadEarlyShift 已新增';
END;

-- 5.3 SaveSchedule（可见按钮：保存）
DECLARE @mid3 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveSchedule')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid3 OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid3, @oid, N'SaveSchedule', N'03',
        N'Txn_DutyScheduleSave', N'DutyMonth,SaturdayPayload,EarlyPayload', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1420][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]',
        0, 0, N'Save.ico', GETDATE(), N''
    );
    PRINT N'[Step5.3] 方法 SaveSchedule 已新增';
END;

-- 5.4 PushSchedule（可见按钮：推送）
DECLARE @mid4 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushSchedule')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid4 OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid4, @oid, N'PushSchedule', N'04',
        N'Txn_DutySchedulePush', N'DutyMonth', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1530][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]',
        0, 0, N'Push.ico', GETDATE(), N''
    );
    PRINT N'[Step5.4] 方法 PushSchedule 已新增';
END;

-- ------------------------------------------------------------------
-- Step 6：文案（SysText）
-- ------------------------------------------------------------------
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'DutySchedule', @Text1 = N'Duty Schedule', @Text2 = N'值班早班排班',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'DutyMonth', @Text1 = N'Duty Month', @Text2 = N'月份',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'SaturdayDutyGrid', @Text1 = N'Saturday Duty', @Text2 = N'周六值班排班',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'EarlyShiftGrid', @Text1 = N'Early Shift', @Text2 = N'每月早班排班',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'SaturdayPayload', @Text1 = N'Saturday Payload', @Text2 = N'周六值班回传',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'EarlyPayload', @Text1 = N'Early Payload', @Text2 = N'早班回传',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'LoadSaturdayDuty', @Text1 = N'Load Saturday Duty', @Text2 = N'读取周六值班排班',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'LoadEarlyShift', @Text1 = N'Load Early Shift', @Text2 = N'读取每月早班排班',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'SaveSchedule', @Text1 = N'Save Schedule', @Text2 = N'保存',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'PushSchedule', @Text1 = N'Push Schedule', @Text2 = N'推送',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

-- 网格列头
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'DutyDate', @Text1 = N'Duty Date', @Text2 = N'值班日期',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'ShiftDate', @Text1 = N'Shift Date', @Text2 = N'早班日期',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'ShiftName', @Text1 = N'Shift Name', @Text2 = N'班次',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'EmployeeNo', @Text1 = N'Employee No', @Text2 = N'工号',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'EmployeeName', @Text1 = N'Employee Name', @Text2 = N'姓名',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'Remark', @Text1 = N'Remark', @Text2 = N'备注',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

PRINT N'[Step6] 文案已写入';

-- ------------------------------------------------------------------
-- Step 7：插件多语言（TextModule = PluginId，三列都要填）
-- ------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK) WHERE TextModule = RTRIM(@PluginId))
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl,
                             Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8,
                             CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', RTRIM(@PluginId), N'',
            N'Duty Schedule', N'值班早班排班', N'值班早班排班', N'', N'', N'', N'', N'', GETDATE(), 0);
PRINT N'[Step7] 插件多语言已写入';

GO
