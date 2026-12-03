-- MX06 改前/改后取数对比：直接执行被改过程，导出 2026-06 ~ 2026-12 的报表矩阵
DECLARE @msg NVARCHAR(MAX) = N'';

EXEC dbo.QMS_GetLineMatReturnData_B
     @I_ReturnMessage = @msg OUTPUT,
     @StartDate = '2026-06-01',
     @EndDate = '2026-12-31';

SELECT @msg AS ReturnMessage;
