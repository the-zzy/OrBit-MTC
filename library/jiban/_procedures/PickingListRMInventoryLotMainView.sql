
-- =============================================
-- Author:		<bill>
-- Create date: <03 22 2012  5:48PM>
-- Description:	为PickingListItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PickingListRMInventoryLotMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT  WW_RMInventory.WWId, WW_RMInventory.LotId, WW_RMInventory.ProductId, VendorDeliveryItemLot.ProductionDate, WW_RMInventory.WorkcenterId, Workcenter.WorkcenterName, WW_RMInventory.CellId, WW_RMInventory.CellName, WW_RMInventory.LotSN,  WW_RMInventory.BoxSN, WW_RMInventory.Qty, UOM.UOMName AS UsageUOMName, 
		Workcenter.WorkcenterDescription,  
		Vendor.VendorName + ' ' + Vendor.VendorDescription AS VendorName
		FROM         Vendor RIGHT OUTER JOIN
		VendorDelivery ON Vendor.VendorId = VendorDelivery.VendorId RIGHT OUTER JOIN
		VendorDeliveryItem ON VendorDelivery.VendorDeliveryId = VendorDeliveryItem.VendorDeliveryId RIGHT OUTER JOIN
		VendorDeliveryItemLot ON VendorDeliveryItem.VendorDeliveryItemId = VendorDeliveryItemLot.VendorDeliveryItemId RIGHT OUTER JOIN
		UOM RIGHT OUTER JOIN
		Product ON UOM.UOMId = Product.UsageUOMId RIGHT OUTER JOIN
		WW_RMInventory INNER JOIN
		Workcenter ON WW_RMInventory.WorkcenterId = Workcenter.WorkcenterId ON Product.ProductId = WW_RMInventory.ProductId ON 
		VendorDeliveryItemLot.LotId = WW_RMInventory.LotId
		WHERE WW_RMInventory.WWId = @I_PKId
		return 0
		 

END