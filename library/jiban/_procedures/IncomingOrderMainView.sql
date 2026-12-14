
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-11>
-- Description:	为IncomingOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IncomingOrderMainView]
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
		VendorDelivery.VendorDeliveryName as IncomingOrderName, 
		VendorDelivery.VendorDeliveryDescription as IncomingOrderDescription, 
		VendorDelivery.VendorDeliveryType as IncomingOrderType,
		VendorDelivery.DeliveryPlanDate, 
		VendorDelivery.DeliveryTrueDate, 
		Factory.FactoryName,
		VendorDelivery.CreateDate,
		VendorDelivery.ModifyDate
	FROM         VendorDelivery 
	LEFT OUTER JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId 
	LEFT OUTER JOIN Factory on Factory.FactoryId=VendorDelivery.FactoryId
	WHERE     (dbo.VendorDelivery.VendorDeliveryId = @I_PKId)
 
	return 0

END