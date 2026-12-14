
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2017-03-27>
-- Description:	为DeliveryOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESDeliveryOrderMainView]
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
		DeliveryOrder.DeliveryOrderId, 
		DeliveryOrder.MESDOName,
		DeliveryOrder.DeliveryOrderName as SAPDOName, 
		DeliveryRelease.VBELN as DeliveryNote,
		case DeliveryOrder.DeliveryOrderStatus 
			when '10' then '未确认' 
			when '20' then '已确认'  
			when '30' then '回写SAP成功'
			when '40' then '回写SAP失败'
			when '50' then '已关闭' end MESStatus ,
		DeliveryOrder.DeliveryStatus as SAPStatus,
        UserCode.UserCodeName + '  '+UserCode.UserCodeDescription as DeliveryOrderType,	
		Customer.CustomerName +' '+ Customer.CustomerAbbr as CustomerName,
		Factory.FactoryName,
		DeliveryOrder.DeliveryPlannedDate,
		DeliveryOrder.LicensePlate,
		DeliveryOrder.UpNumber, 
		DeliveryOrder.ContainerNumber,
		DeliveryOrder.DeliveryDriver,
		DeliveryOrder.CreateDate,
		SysUser1.UserName as CreateUserName,
		DeliveryOrder.AffirmDate,
		SysUser2.UserName as AffirmUserName,
		RTRIM(ltrim(ShippingSite.ShippingCountry))+'-'+RTRIM(ltrim(ShippingSite.ShippingPrivete))+'-'+RTRIM(ltrim(ShippingSite.ShippingAddress)) as ShippingAddress,
		DeliveryOrder.SAPMessage
	FROM   DeliveryOrder
	inner join DeliveryRelease on DeliveryRelease.DeliveryReleaseId=DeliveryOrder.DeliveryReleaseId
	LEFT JOIN UserCode ON UserCode.UserCodeId = DeliveryOrder.DeliveryOrderTypeId  
	LEFT JOIN Customer ON Customer.CustomerId = DeliveryOrder.CustomerId 
	LEFT JOIN Factory ON Factory.FactoryId = DeliveryOrder.FactoryId
	LEFT JOIN SysUser SysUser1 ON SysUser1.UserId = DeliveryOrder.CreateUserId
	LEFT JOIN SysUser SysUser2 ON SysUser2.UserId = DeliveryOrder.CreateUserId
	LEFT JOIN ShippingSite ON  DeliveryOrder.shippingsiteid=ShippingSite.ShippingSiteid
	where DeliveryOrder.DeliveryOrderId=@I_PKId

	return 0

END
