-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：新增两个可见按钮 AddScheduleRow / DeleteScheduleRow（纯客户端入口）
-- 原因：网格增删行改为脚本明确控制（Override.AllowAddNew/AllowDelete/AllowUpdate），
--       再配两个显式按钮，不依赖键盘 Delete 键和行选择器的默认行为。
--       按钮 SQLDoTxn 留空，逻辑在 ObjectScript.ButtonClick。
-- 幂等：可重跑
-- =============================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @oid CHAR(12) = N'';
SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'DutySchedule';

IF @oid = N''
BEGIN
    RAISERROR(N'找不到事务对象 DutySchedule，未执行', 16, 1);
    RETURN;
END;

-- ------------------------------------------------------------------
-- 1. 按钮 AddScheduleRow（新增行）
-- ------------------------------------------------------------------
DECLARE @mid1 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'AddScheduleRow')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid1 OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid1, @oid, N'AddScheduleRow', N'07',
        N'', N'', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1200][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]',
        0, 0, N'Add.ico', GETDATE(), N''
    );
    PRINT N'>> 按钮 AddScheduleRow 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    SQLDoTxn = N'', TxnParameter = N'', IsHidden = 0, RefreshGridParameter = N'',
           UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1200][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]',
           ButtonPicture = N'Add.ico'
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'AddScheduleRow';
    PRINT N'>> 按钮 AddScheduleRow 已存在，定义已对齐';
END;

-- ------------------------------------------------------------------
-- 2. 按钮 DeleteScheduleRow（删除当前行）
-- ------------------------------------------------------------------
DECLARE @mid2 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'DeleteScheduleRow')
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
        @mid2, @oid, N'DeleteScheduleRow', N'08',
        N'', N'', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1310][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]',
        0, 0, N'Delete.ico', GETDATE(), N''
    );
    PRINT N'>> 按钮 DeleteScheduleRow 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    SQLDoTxn = N'', TxnParameter = N'', IsHidden = 0, RefreshGridParameter = N'',
           UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1310][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]',
           ButtonPicture = N'Delete.ico'
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'DeleteScheduleRow';
    PRINT N'>> 按钮 DeleteScheduleRow 已存在，定义已对齐';
END;

-- ------------------------------------------------------------------
-- 3. 文案
-- ------------------------------------------------------------------
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'AddScheduleRow', @Text1 = N'Add Row', @Text2 = N'新增行',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'DeleteScheduleRow', @Text1 = N'Delete Row', @Text2 = N'删除当前行',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

GO
