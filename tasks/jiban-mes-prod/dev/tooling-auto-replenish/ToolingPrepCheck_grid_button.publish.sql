-- 需求5：工装准备情况核对（TPCK）—— 把【ToolingCheckByDate】挂到网格参数 ToolingPrepGrid 下
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 机制（2026-12-09 查证）：
--   · 网格参数（IsGrid=1）的「值列表级联参数」字段 LinkToValueListParameter 里填 [方法名]，
--     表示**选中该网格的某一行时自动触发这个方法**（用 [] 标识）。
--   · 方法的 TxnParameter 是**页面参数名**列表，跟网格选中行没关系；
--     网格选中行的值靠客户端脚本的 RowSelected(ParameterName, CellA, CellB) 事件拿到
--     （CellA = 选中行第一列的值 = 主网格的计划日期）。
--   · 所以：新增隐藏参数 ToolingSelectedDate 存选中日期，
--     客户端 RowSelected 写入它，再调 ToolingPrepCheckDoMethod @PlanDate 查当天明细。
--
-- 本脚本做三件事：
--   1) 新增隐藏参数 ToolingSelectedDate（存网格选中行的计划日期）
--   2) 网格参数 ToolingPrepGrid 的 LinkToValueListParameter = N'[ToolingCheckByDate]'
--   3) 方法 ToolingCheckByDate 隐藏（IsHidden=1）——它是网格的级联动作，不单独显示按钮
--
-- ⚠️ 客户端要重新登入才生效（新参数 + 新脚本）。

SET NOCOUNT ON;

DECLARE @ObjId CHAR(12);
SELECT @ObjId = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'ToolingPrepCheck';

IF ISNULL(@ObjId, '') = ''
BEGIN
    RAISERROR(N'找不到事务对象 ToolingPrepCheck', 16, 1);
    RETURN;
END;

-- ---------- 1) 隐藏参数 ToolingSelectedDate：存网格选中行的计划日期 ----------
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
               WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingSelectedDate')
BEGIN
    DECLARE @pid CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @ObjId, N'ToolingSelectedDate', N'C', N'06',
        0, 0, N'', N'', 1, 1,
        N'', 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'', N'', N'', N'', GETDATE()
    );
    PRINT N'>> 新增参数 ToolingSelectedDate（隐藏，存网格选中行日期）';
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
    WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingSelectedDate';
    PRINT N'>> 参数 ToolingSelectedDate 已对齐';
END;

-- ---------- 2) 网格参数 ToolingPrepGrid 挂级联按钮 ----------
UPDATE dbo.MESTxnObjectParameter
SET LinkToValueListParameter = N'[ToolingCheckByDate]'
WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingPrepGrid';
PRINT N'>> ToolingPrepGrid 已挂 [ToolingCheckByDate]';

-- ---------- 3) 方法 ToolingCheckByDate：隐藏（级联动作，不单独显示按钮） ----------
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ToolingCheckByDate')
BEGIN
    DECLARE @mid CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid, @ObjId, N'ToolingCheckByDate', N'05',
        N'', N'', 1, N'ToolingDiffGrid',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 新增方法 ToolingCheckByDate（隐藏，网格级联）';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET MethodSequence = N'05', SQLDoTxn = N'', TxnParameter = N'', IsHidden = 1,
        RefreshGridParameter = N'ToolingDiffGrid',
        IsBeforeRunningConfirm = 0, IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
        PromptMessage = N'', AccessCode = N'', LabelCopies = 1, LabelLeftMargin = 0, LabelTopMargin = 0,
        LabelFileSP = N'', LabelFileName = N'', IsWriteToPort = 0, PortNumber = N'LPT1:',
        UIStyle = N'',
        IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N''
    WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ToolingCheckByDate';
    PRINT N'>> 方法 ToolingCheckByDate 已对齐（隐藏）';
END;

-- 按钮/动作文案（级联动作也会按方法名取文案）
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextOwner = N'[Public Text]' AND TextModule = N'ToolingCheckByDate')
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2,
                             Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', N'ToolingCheckByDate', N'',
            N'ToolingCheckByDate', N'查看选中日明细', N'', N'', N'', N'', N'', N'', GETDATE(), 0);

PRINT N'>> 动作文案已加';
GO

-- 自检：参数（含网格级联）+ 方法
SELECT RTRIM(TxnParameterName) AS ParamName,
       IsGrid,
       IsHidden,
       RTRIM(ISNULL(LinkToValueListParameter, N'')) AS CascadeTo
FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
                        WHERE MESTxnObjectName = N'ToolingPrepCheck')
ORDER BY ParameterSequence;

SELECT RTRIM(MESTxnObjectMethodName) AS MethodName,
       RTRIM(MethodSequence) AS Seq,
       IsHidden,
       RTRIM(ISNULL(SQLDoTxn, N'')) AS SQLDoTxn,
       RTRIM(ISNULL(RefreshGridParameter, N'')) AS RefreshGrid
FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
                        WHERE MESTxnObjectName = N'ToolingPrepCheck')
ORDER BY MethodSequence;
GO
