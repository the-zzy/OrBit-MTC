-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：清掉按钮图标（现场反馈「图标都没有」，客户端图标库里没有 Save.ico / Push.ico / Add.ico / Delete.ico）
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

UPDATE dbo.MESTxnObjectMethod
SET    ButtonPicture = N''
WHERE  MESTxnObjectId = @oid
  AND  ISNULL(ButtonPicture, N'') <> N'';

PRINT N'>> 按钮图标已清空（只显示文字）';

GO
