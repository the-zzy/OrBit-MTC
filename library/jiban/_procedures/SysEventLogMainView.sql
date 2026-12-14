-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取事件日志-SysEventLog主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysEventLogMainView]
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     SysEventLog.EventLogId, SysParameter.ParameterDescription AS EventType, SysEventLog.CreateDate, SysEventLog.SysApplicationName, 
						  SysEventLog.EventObject, SysEventLog.WindowsUser, SysEventLog.OrBitUser, SysEventLog.Computer, SysEventLog.IPAddress, 
						  SysEventLog.EventLog
	FROM         SysEventLog INNER JOIN
						  SysParameter ON SysEventLog.EventType = SysParameter.ParameterValue
	WHERE     (SysParameter.ParameterName = '[Event Type]') AND (SysEventLog.EventLogId = @I_PKId)
END
