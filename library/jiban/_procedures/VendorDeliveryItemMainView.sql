
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryItemMainView]
@I_PKId char(12) =''	--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT PO.POId, PO.POName, VendorDeliveryItem.POItemId, Product.ProductId, ProductRoot.ProductName AS ProductName, 
		Product.ProductDescription, Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery ,
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ReceivedQty,
		ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(t1.StartedQty, 0), 0) AS NStartedQty, 
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived) as ItemQtyReceived,
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected,
		Vendor_Product.StandardQtyOfLot, Vendor_Product.StandardLotQtyOfBox 
	FROM VendorDeliveryItem 
	INNER JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId 
	INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId 
	INNER JOIN PO ON PO.POId = VendorDeliveryItem.POId 
	INNER JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId 
	--INNER JOIN Vendor ON Vendor.VendorId = VendorDeliveryItem.VendorId 
	INNER JOIN UOM ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId 
	INNER JOIN Vendor_Product ON VendorDeliveryItem.ProductId = Vendor_Product.ProductId 
	LEFT JOIN	(SELECT SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
				FROM VendorDeliveryItemLot where ISNULL(VendorDeliveryItemLot.IsCancel,0)=0 GROUP BY VendorDeliveryItemId 
				) AS t1 ON VendorDeliveryItem.VendorDeliveryItemId = t1.VendorDeliveryItemId
	WHERE VendorDeliveryItem.VendorDeliveryItemId = @I_PKId

	return 0

END