-- TV07 总装侧执行链：QMS_GetLineMatReturnData_remote → [10.250.9.38].TV.dbo.QMS_GetLineMatReturnData_B
DECLARE @msg NVARCHAR(MAX) = N'';

EXEC dbo.QMS_GetLineMatReturnData_remote
     @I_ReturnMessage = @msg OUTPUT,
     @StartDate = '2026-06-01',
     @EndDate = '2026-12-31';

SELECT @msg AS ReturnMessage;
