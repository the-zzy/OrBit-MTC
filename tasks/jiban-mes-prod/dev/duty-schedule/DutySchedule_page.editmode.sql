-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 改造：网格改「默认只读 + 编辑按钮解锁」模式
--   1. 新增可见按钮 EditSchedule（客户端脚本处理，SQLDoTxn 为空）
--   2. 隐藏 AddScheduleRow（新增行改由网格底部模板行直接填）
--   3. 六个可见按钮重新排布：660 / 770 / 880 / 990 / 1100 / 1210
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
-- 1. 新增客户端方法 EditSchedule（编辑模式开关）
-- ------------------------------------------------------------------
DECLARE @mid CHAR(12) = N'';
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
               WHERE MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'EditSchedule')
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
        @mid, @oid, N'EditSchedule', N'09',
        N'', N'', 0, N'',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 方法 EditSchedule 已新增';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    SQLDoTxn = N'',
           TxnParameter = N'',
           IsHidden = 0,
           RefreshGridParameter = N''
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'EditSchedule';
    PRINT N'>> 方法 EditSchedule 已存在，定义已对齐';
END;

-- ------------------------------------------------------------------
-- 2. 新增行改由模板行完成，隐藏 AddScheduleRow
-- ------------------------------------------------------------------
UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 1
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'AddScheduleRow';

-- ------------------------------------------------------------------
-- 3. 按钮重新排布（六个可见按钮，间距 110）
-- ------------------------------------------------------------------
DECLARE @base NVARCHAR(400) = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|660][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadSaturdayDuty';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|770][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadEarlyShift';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|880][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'EditSchedule';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|990][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'DeleteScheduleRow';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1100][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveSchedule';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1210][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushSchedule';

-- ------------------------------------------------------------------
-- 4. 按钮文案
-- ------------------------------------------------------------------
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'EditSchedule', @Text1 = N'Edit', @Text2 = N'编辑',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

PRINT N'>> 编辑模式按钮已配置：660 / 770 / 880 / 990 / 1100 / 1210';

SELECT RTRIM(MESTxnObjectMethodName) AS MethodName,
       IsHidden,
       RTRIM(ISNULL(UIStyle, N'')) AS UIStyle
FROM   dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE  MESTxnObjectId = @oid
  AND  MESTxnObjectMethodName IN (N'LoadSaturdayDuty', N'LoadEarlyShift', N'EditSchedule',
                                  N'DeleteScheduleRow', N'SaveSchedule', N'PushSchedule',
                                  N'AddScheduleRow')
ORDER BY MethodSequence;
GO
