-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：月份参数 DutyMonth 由日期控件（D）改成文本框（C）
-- 原因：需求要求「默认指定月份为这个月」。日期控件只能传 yyyy-MM-dd，
--       传不了 yyyy-MM；文本框才能让默认月份与用户输入用同一种格式，
--       也才能由客户端脚本写入默认当月（Scripter.SetParameterValue）。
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

UPDATE dbo.MESTxnObjectParameter
SET    DataType = N'C',
       IsShowTime = 0,
       UIStyleLabel = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|5]',
       UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|80][LocationY|22][SizeHeight|25][SizeWidth|130][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND TxnParameterName = N'DutyMonth';

PRINT N'>> 参数 DutyMonth 已改为文本框（格式 yyyy-MM）';

-- 提示文案写清格式
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'DutyMonth', @Text1 = N'Duty Month', @Text2 = N'月份(格式 2026-12)',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

GO
