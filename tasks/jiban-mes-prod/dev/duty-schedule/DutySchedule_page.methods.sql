-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：把「保存」「推送」两个可见按钮改成纯客户端入口，
--        服务端过程改由隐藏方法 SaveScheduleData / PushScheduleData 触发。
-- 原因：保存需要客户端先把两个网格的内容读出来（JSON）再回传，
--       按钮直接绑服务端过程读不到网格编辑内容。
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
-- 1. 可见按钮 SaveSchedule：SQLDoTxn 置空，逻辑在客户端脚本
-- ------------------------------------------------------------------
UPDATE dbo.MESTxnObjectMethod
SET    SQLDoTxn = N'',
       TxnParameter = N'',
       IsHidden = 0
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveSchedule';

-- ------------------------------------------------------------------
-- 2. 可见按钮 PushSchedule：SQLDoTxn 置空，逻辑在客户端脚本
-- ------------------------------------------------------------------
UPDATE dbo.MESTxnObjectMethod
SET    SQLDoTxn = N'',
       TxnParameter = N'',
       IsHidden = 0
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushSchedule';

-- ------------------------------------------------------------------
-- 3. 隐藏方法 SaveScheduleData -> Txn_DutyScheduleSave
-- ------------------------------------------------------------------
DECLARE @mid1 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveScheduleData')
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
        @mid1, @oid, N'SaveScheduleData', N'05',
        N'Txn_DutyScheduleSave', N'DutyMonth,SaturdayPayload,EarlyPayload', 1, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 方法 SaveScheduleData 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    SQLDoTxn = N'Txn_DutyScheduleSave',
           TxnParameter = N'DutyMonth,SaturdayPayload,EarlyPayload',
           IsHidden = 1, RefreshGridParameter = N''
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveScheduleData';
    PRINT N'>> 方法 SaveScheduleData 已存在，定义已对齐';
END;

-- ------------------------------------------------------------------
-- 4. 隐藏方法 PushScheduleData -> Txn_DutySchedulePush
-- ------------------------------------------------------------------
DECLARE @mid2 CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushScheduleData')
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
        @mid2, @oid, N'PushScheduleData', N'06',
        N'Txn_DutySchedulePush', N'DutyMonth', 1, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 方法 PushScheduleData 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    SQLDoTxn = N'Txn_DutySchedulePush',
           TxnParameter = N'DutyMonth',
           IsHidden = 1, RefreshGridParameter = N''
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushScheduleData';
    PRINT N'>> 方法 PushScheduleData 已存在，定义已对齐';
END;

-- ------------------------------------------------------------------
-- 5. 文案
-- ------------------------------------------------------------------
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'SaveScheduleData', @Text1 = N'Save Schedule Data', @Text2 = N'保存数据',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'PushScheduleData', @Text1 = N'Push Schedule Data', @Text2 = N'推送数据',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

GO
