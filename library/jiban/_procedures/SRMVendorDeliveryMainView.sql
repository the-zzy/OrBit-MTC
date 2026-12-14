
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:53AM>
-- Description:	为VendorDelivery创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SRMVendorDeliveryMainView]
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
		VendorDelivery.VendorDeliveryId,
		VendorDelivery.VendorDeliveryName, 
		VendorDelivery.VendorId, 
		Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, 
		VendorDelivery.VendorDeliveryDescription, 
		VendorDelivery.Driver, 
		VendorDelivery.Truck, 
		VendorDelivery.DeliveryTrueDate, 
		CASE VendorDelivery.CreateUser when '' then SysUser_1.UserName else VendorDelivery.CreateUser end AS CreateUserName,
		VendorDelivery.CreateDate,
		CASE VendorDelivery.ApproveUser when '' then SysUser.UserName else VendorDelivery.ApproveUser end AS ApproveUserName,
		VendorDelivery.ApproveDate,
		VendorDelivery.ModifyDate
	FROM         VendorDelivery 
	LEFT OUTER JOIN SysUser ON VendorDelivery.ApproveUserId = SysUser.UserId 
	LEFT OUTER JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId 
	LEFT OUTER JOIN SysUser AS SysUser_1 ON VendorDelivery.CreateUserId = SysUser_1.UserId 
	WHERE     (dbo.VendorDelivery.VendorDeliveryId = @I_PKId)
 
	return 0

END