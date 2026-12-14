
-- =============================================
-- Author:		<bill>
-- Create date: <10 18 2012 11:11AM>
-- Description:	为SPCProject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SPCProjectMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

SELECT     dbo.SPCProject.SPCProjectName, dbo.SPCProject.SPCProjectDescription, dbo.SPCProject.SPCChartType, dbo.SPCProject.FontSize, 
                      dbo.SPCProject.VIsFrequencyHistogram, dbo.SPCProject.CustomerId, dbo.Customer.CustomerName + ' ' + dbo.Customer.CustomerDescription AS CustomerName, 
                      dbo.SPCProject.VNumSamplesPerSubGroup, dbo.SPCProject.VNumDataPointsInView, dbo.SPCProject.VSampleDecimalPrecision, 
                      dbo.SPCProject.VCalcDecimalPrecision, dbo.SPCProject.VIsShowTableHeader, dbo.SPCProject.IsShowSample, dbo.SPCProject.IsShowCP, dbo.SPCProject.IsShowCPK, 
                      dbo.SPCProject.IsShowCPL, dbo.SPCProject.IsShowCPM, dbo.SPCProject.IsShowCPU, dbo.SPCProject.IsShowCustom_PC, dbo.SPCProject.IsShowPP, 
                      dbo.SPCProject.IsShowPPK, dbo.SPCProject.IsShowPPL, dbo.SPCProject.IsShowPPU ,dbo.SPCProject.IsAlramA, dbo.SPCProject.IsAlarmB,  '' as AlramlLine, dbo.SPCProject.IsAlarmC, 
                      dbo.SPCProject.AlarmCPoint,  '' as AlramlLine0, dbo.SPCProject.IsAlarmD, dbo.SPCProject.AlarmDPoint,  '' as AlramlLine1, 
                      dbo.SPCProject.IsAlarmE, dbo.SPCProject.AlarmEPoint, '' as AlramlLine2, dbo.SPCProject.IsAlarmF, 
                      dbo.SPCProject.AlarmFPoint,  '' as AlramlLine3, dbo.SPCProject.IsAlarmG, dbo.SPCProject.AlarmGPoint, '' as AlramlLine4, dbo.SPCProject.IsAlarmH, dbo.SPCProject.AlarmHPoint, 
                      '' as AlramlLine5, dbo.SPCProject.IsAlarmI, dbo.SPCProject.AlarmIPoint, '' as AlramlLine1,
                      dbo.SPCProject.IsSendMessage, dbo.SPCProject.MessageAlramA, dbo.SPCProject.MessageAlramB, dbo.SPCProject.MessageAlramC, dbo.SPCProject.IsSendEMail, 
                      dbo.SPCProject.EMailAlramA, dbo.SPCProject.EMailAlramB, dbo.SPCProject.EMailAlramC, dbo.SysUser.UserName AS CreateUserName, dbo.SPCProject.CreateDate, 
                      dbo.SPCProject.ANumSamplesPerSubGroup, dbo.SPCProject.ANumDataPointsInView, dbo.SPCProject.ADefectGroupId, dbo.SPCProject.AGoodCodeId, 
                      dbo.SPCProject.ADefectCodeAId, dbo.SPCProject.ADefectCodeBId, dbo.SPCProject.ADefectCodeCId, dbo.SPCProject.ADefectCodeDId, dbo.SPCProject.ADefectCodeEId, 
                      dbo.ReasonGroup.ReasonGroupName AS DefectGroupName, dbo.UserCode.UserCodeName + ' ' + dbo.UserCode.UserCodeDescription AS GoodCode, 
                      UserCode_1.UserCodeName + ' ' + UserCode_1.UserCodeDescription AS DefectCodeA, 
                      UserCode_2.UserCodeName + ' ' + UserCode_2.UserCodeDescription AS DefectCodeB, 
                      UserCode_3.UserCodeName + ' ' + UserCode_3.UserCodeDescription AS DefectCodeC, 
                      UserCode_4.UserCodeName + ' ' + UserCode_4.UserCodeDescription AS DefectCodeD, 
                      UserCode_5.UserCodeName + ' ' + UserCode_5.UserCodeDescription AS DefectCodeE
FROM         dbo.SPCProject LEFT OUTER JOIN
                      dbo.UserCode ON dbo.SPCProject.AGoodCodeId = dbo.UserCode.UserCodeId LEFT OUTER JOIN
                      dbo.UserCode AS UserCode_5 ON dbo.SPCProject.ADefectCodeEId = UserCode_5.UserCodeId LEFT OUTER JOIN
                      dbo.UserCode AS UserCode_4 ON dbo.SPCProject.ADefectCodeDId = UserCode_4.UserCodeId LEFT OUTER JOIN
                      dbo.UserCode AS UserCode_3 ON dbo.SPCProject.ADefectCodeCId = UserCode_3.UserCodeId LEFT OUTER JOIN
                      dbo.UserCode AS UserCode_2 ON dbo.SPCProject.ADefectCodeBId = UserCode_2.UserCodeId LEFT OUTER JOIN
                      dbo.UserCode AS UserCode_1 ON dbo.SPCProject.ADefectCodeAId = UserCode_1.UserCodeId LEFT OUTER JOIN
                      dbo.ReasonGroup ON dbo.SPCProject.ADefectGroupId = dbo.ReasonGroup.ReasonGroupId LEFT OUTER JOIN
                      dbo.SysUser ON dbo.SPCProject.CreateUserId = dbo.SysUser.UserId LEFT OUTER JOIN
                      dbo.Customer ON dbo.SPCProject.CustomerId = dbo.Customer.CustomerId		
					where SPCProjectId=@I_PKId
		
	    return 0

END