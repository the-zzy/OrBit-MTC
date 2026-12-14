
-- =============================================
-- Author:		<andraw>
-- Create date: <04 21 2016 10:38AM>
-- Description:	为DeliveryOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryOrderMainView]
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
		DeliveryOrder.DeliveryOrderName, 
		case DeliveryOrder.DeliveryOrderStatus when '10' then '未确认' when '20' then '已确认' end MESStatus ,
		DeliveryOrder.DeliveryStatus as SAPStatus,
        UserCode.UserCodeName + '  '+UserCode.UserCodeDescription as DeliveryOrderType,
		DeliveryOrder.DeliveryPlannedDate,
		Customer.CustomerName +' '+ Customer.CustomerAbbr as CustomerName,
		Factory.FactoryName ,
		DeliveryOrder.DeliveryDriver,
		DeliveryOrder.LicensePlate,
		DeliveryOrder.ContainerNumber,
		DeliveryOrder.CreateDate,
		DeliveryOrder.ModifyDate
	FROM   DeliveryOrder
	LEFT JOIN UserCode ON UserCode.UserCodeId = DeliveryOrder.DeliveryOrderTypeId  
	LEFT JOIN Customer ON Customer.CustomerId = DeliveryOrder.CustomerId 
	LEFT JOIN Factory ON Factory.FactoryId = DeliveryOrder.FactoryId
	LEFT JOIN SysUser ON SysUser.UserId = DeliveryOrder.CreateUserId
	where DeliveryOrder.DeliveryOrderId=@I_PKId and ISNULL(DeliveryOrder.DeleteFlag,'')<>'X'

	return 0

END