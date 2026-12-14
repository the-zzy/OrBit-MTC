
-- =============================================
-- Author:		<Billy>
-- Create date: <2018.11.30>
-- Description:	为OrderFieldSetting DIP工单预置主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingDIPMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT    
		OFS.OrderFieldSettingId,
		OFS.SOName,
		OFS.SOItemId,
		OFS.OrderName,  
		OFS.SOName+'-'+SOItem.LineSequence as SOName,
		OFS.ProductId,
		ofs.Productname,OFS.SwVersion,ofs.HwVersion,
		OFS.Quantity  as Quantity ,
		SU.UserName+' '+SU.UserDescription as CreateUserName,OFS.ROKUPId,OFS.Country,OFS.CustomerModel, 
		OFS.Trademark, OFS.OrderSort, OFS.RemoteControlType, 
		OFS.KeyName, OFS.Device, OFS.PID, 
		OFS.CreateDate,OFS.ModifyDate
	FROM        OrderFieldSetting OFS
	LEFT JOIN SysUser SU ON OFS.CreateUserId=SU.UserId
	left join SOItem on OFS.SOItemId=SOItem.SOItemId
	where OFS.OrderFieldSettingId=@I_PKId
	
	return 0

END







