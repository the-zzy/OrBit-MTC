-- =====================================================================
-- 测试发送 2026-12-08 完成的成品订单邮件（第一封 6 条，第二封 ONN 1 条）
-- =====================================================================
SET NOCOUNT ON;
DECLARE @Msg NVARCHAR(MAX) = N'';
DECLARE @Rc INT = 0;
EXEC @Rc = dbo.Auto_SKDOrderCompletedSendMail
    @I_ReturnMessage = @Msg OUTPUT,
    @SendDate = '2026-12-08';
SELECT @Rc AS ReturnCode, @Msg AS ReturnMessage;
