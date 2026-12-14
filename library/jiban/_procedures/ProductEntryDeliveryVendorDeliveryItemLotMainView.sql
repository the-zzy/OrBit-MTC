
-- =============================================
-- Author:		<bill>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductEntryDeliveryVendorDeliveryItemLotMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

 

	SELECT     VendorDeliveryItemLot.VendorDeliveryItemLotId, VendorDeliveryItemLot.ProductEntryItemId, VendorDeliveryItemLot.LotSN, VendorDeliveryItemLot.BoxSN, 
	VendorDeliveryItemLot.LotQty, PO.POName, VendorDelivery.VendorDeliveryName, VendorDeliveryItemLot.ProductionDateCode, 
	VendorDeliveryItemLot.CreateDate
	FROM         PO RIGHT OUTER JOIN
	VendorDeliveryItem ON PO.POId = VendorDeliveryItem.POId LEFT OUTER JOIN
	VendorDelivery ON VendorDeliveryItem.VendorDeliveryId = VendorDelivery.VendorDeliveryId RIGHT OUTER JOIN
	VendorDeliveryItemLot INNER JOIN
	ProductEntryItem ON VendorDeliveryItemLot.ProductEntryItemId = ProductEntryItem.ProductEntryItemId ON 
	VendorDeliveryItem.VendorDeliveryItemId = VendorDeliveryItemLot.VendorDeliveryItemId
	where VendorDeliveryItemLotId=@I_PKId
	return 0


 
	--SELECT VendorDeliveryItemLot.VendorDeliveryItemLotId, VendorDeliveryItemLot.ProductEntryItemId, VendorDeliveryItemLot.LotSN, VendorDeliveryItemLot.BoxSN, 
	--VendorDeliveryItemLot.LotQty, ProductRoot.ProductName, Product.ProductDescription, VendorDeliveryItemLot.ProductionDateCode, 
	--VendorDeliveryItemLot.CreateDate
	--FROM VendorDeliveryItemLot INNER JOIN
	--ProductEntryItem ON VendorDeliveryItemLot.ProductEntryItemId = ProductEntryItem.ProductEntryItemId INNER JOIN
	--Product ON ProductEntryItem.ProductId = Product.ProductId INNER JOIN
	--ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
	--where VendorDeliveryItemLotId=@I_PKId
	--return 0

END



 