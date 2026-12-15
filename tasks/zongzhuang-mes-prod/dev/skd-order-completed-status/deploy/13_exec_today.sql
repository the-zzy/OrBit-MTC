-- =====================================================================
-- 手动执行今日完成订单邮件
-- =====================================================================
SET NOCOUNT ON;
DECLARE @Msg NVARCHAR(MAX) = N'';
DECLARE @Rc INT = 0;
EXEC @Rc = dbo.Auto_SKDOrderCompletedSendMail
    @I_ReturnMessage = @Msg OUTPUT;
SELECT @Rc AS ReturnCode, @Msg AS ReturnMessage;
