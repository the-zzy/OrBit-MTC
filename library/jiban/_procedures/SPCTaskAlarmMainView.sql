
-- =============================================
-- Author:		<henry>
-- Create date: <11 11 2012  7:31PM>
-- Description:	为SPCTaskAlarm创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SPCTaskAlarmMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.SPCTaskAlarm.SPCTaskAlarmName, dbo.SPCTaskAlarm.SPCTaskAlarmLevel, dbo.SPCTaskAlarm.SPCTaskAlarmMessage, 
                      dbo.SPCTaskAlarm.SPCTaskAlarmPictureFile, dbo.SPCTaskAlarm.SPCTaskMOName, dbo.SPCTaskAlarm.SPCTaskLotSN, dbo.SPCTaskAlarm.SPCTaskOperator, 
                      dbo.SPCTaskAlarm.SPCTaskOperatePC, dbo.SPCTaskAlarm.SPCTaskAlarmDate, dbo.SPCTaskAlarm.SPCTaskSentUser, dbo.SPCTaskAlarm.SPCTaskSentEmail, 
                      dbo.SPCTaskAlarm.SPCActionResult, dbo.SPCTaskAlarm.AlarmReasonId, UserCode_1.UserCodeName + ' ' + UserCode_1.UserCodeDescription AS AlarmReason, 
                      dbo.SPCTaskAlarm.AlarmAnalysis, dbo.SPCTaskAlarm.ProcessDescription, dbo.SPCTaskAlarm.AlarmResultId, 
                      dbo.UserCode.UserCodeName + ' ' + dbo.UserCode.UserCodeDescription AS AlarmResult, dbo.SysUser.UserName as ProcessUser, dbo.SPCTaskAlarm.ProcessDate
				FROM         dbo.SPCTaskAlarm LEFT OUTER JOIN
                      dbo.UserCode ON dbo.SPCTaskAlarm.AlarmResultId = dbo.UserCode.UserCodeId LEFT OUTER JOIN
                      dbo.UserCode AS UserCode_1 ON dbo.SPCTaskAlarm.AlarmReasonId = UserCode_1.UserCodeId LEFT OUTER JOIN
                      dbo.SysUser ON dbo.SPCTaskAlarm.ProcessUserId = dbo.SysUser.UserId
			where SPCTaskAlarmId=@I_PKId
			return 0

END