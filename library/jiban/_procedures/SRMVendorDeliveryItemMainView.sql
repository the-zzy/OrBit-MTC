
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SRMVendorDeliveryItemMainView]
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
	    VendorDeliveryItem .VendorDeliveryItemId,  
		PO.POId, 
		PO.POName, poitem.ItemSequence ,
		VendorDeliveryItem.POItemId, 
		Product.ProductId, 
        ProductRoot.ProductName AS ProductName,  
		convert(decimal(18,4),VendorDeliveryItem.QtyScan) as Recivedqty,
		Convert(decimal(18,4),VendorDeliveryItem.ItemQtyDelivery -VendorDeliveryItem.ItemQtyRejected -VendorDeliveryItem.ItemQtyReceived - ISNULL(QtyScan,0) - ISNULL(SapRejectqty,0))  as Receivedqty,
		Convert(decimal(18,4),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery ,
		CONVERT(DECIMAL(18,4),VendorDeliveryItem.ItemQtyDelivery -ISNULL(t1.StartedQty,0)) AS NstartedQty,
		Convert(decimal(18,4),VendorDeliveryItem.ItemQtyReceived) as ItemQtyReceived,
		Convert(decimal(18,4),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected,
		Product.ProductDescription		
	FROM  VendorDeliveryItem 
	LEFT JOIN ProductRoot 
	LEFT JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId ON VendorDeliveryItem.ProductId = Product.ProductId 
	LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId 
	LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId 
	LEFT JOIN Vendor ON Vendor.VendorId = VendorDeliveryItem.VendorId 
	LEFT JOIN (SELECT SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
		FROM  VendorDeliveryItemLot where ISNULL(VendorDeliveryItemLot.IsCancel,0)=0
                GROUP BY VendorDeliveryItemId) AS t1 ON VendorDeliveryItem.VendorDeliveryItemId = t1.VendorDeliveryItemId

	WHERE     (VendorDeliveryItem.VendorDeliveryItemId = @I_PKId)
			
	return 0
	--- select top 1 * from poitem
END