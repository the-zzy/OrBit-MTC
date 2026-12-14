
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为VendorDeliveryItemLot创建主视图
-- =============================================
CREATE  PROCEDURE [dbo].[MIIncomingOrderMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	
    SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
            VendorDelivery.VendorDeliveryDescription AS IncomingOrderDescription,
            VendorDelivery.VendorDeliveryType AS IncomingOrderType, VendorDelivery.DeliveryPlanDate,
            VendorDelivery.DeliveryTrueDate, Factory.FactoryName, VendorDelivery.CreateDate, VendorDelivery.ModifyDate
    FROM    VendorDelivery
    LEFT  JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
    LEFT  JOIN Factory ON Factory.FactoryId = VendorDelivery.FactoryId
    WHERE   dbo.VendorDelivery.VendorDeliveryId = @I_PKId; 
 
    RETURN 0;

END;

