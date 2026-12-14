
-- =============================================
-- Author:		<1002873>
-- Create date: <08  2 2024  3:35PM>
-- Description:	为OrderFieldSettingCheck创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingCheckMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT    
		b.SOName,
		b.OrderName,  
		b.ProductId,
		b.Productname,
		b.SwVersion,
		b.HwVersion,
		b.Quantity,
		b.ROKUPId,
		b.Country,
		b.CustomerModel, 
		b.Trademark, 
		b.OrderSort, 
		b.RemoteControlType, 
		b.KeyName, 
		b.Device, 
		b.PID, 
		SU.UserName+' '+SU.UserDescription as CreateUserName,
		b.CreateDate,
		b.ModifyDate,
		
		a.IsAudit,
		a.AuditUser + ' ' + d.PersonName AS AuditUser,
		a.AuditDate,
		a.Remark
	FROM OrderFieldSettingCheck a
	INNER JOIN OrderFieldSetting b ON a.OrderFieldSettingId = b.OrderFieldSettingId
	LEFT JOIN SysUser SU ON b.CreateUserId=SU.UserId
	LEFT JOIN PersonInfo d ON a.AuditUser = d.PersonNumber 
	where a.OrderFieldSettingCheckId = @I_PKId

END