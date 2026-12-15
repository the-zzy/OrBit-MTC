-- =====================================================================
-- 手动发送一封 SKD 成品订单完成清单邮件（测试/补发）
-- 说明：今天（2026-12-15）按主查询口径无已完成订单，手动使用最近有数据的
--       2026-12-14 发送一封给 zhuozhenyu@szmtc.com.cn。
-- =====================================================================
SET NOCOUNT ON;
DECLARE @Msg NVARCHAR(MAX) = N'';
DECLARE @Rc INT = 0;
EXEC @Rc = dbo.Auto_SKDOrderCompletedSendMail
    @I_ReturnMessage = @Msg OUTPUT,
    @SendDate = '2026-12-14';
SELECT @Rc AS ReturnCode, @Msg AS ReturnMessage;
