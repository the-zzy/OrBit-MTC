
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	
-- =============================================
CREATE   PROCEDURE [dbo].[MIIncomingOrderItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.VendorId,
            Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, Product.ProductId,
            [dbo].[RemoveZero](p.Vendor_ProductKey) AS ProductName, VendorDeliveryItem.ItemQtyDelivery,
            p.Vendor_ProductDesc ProductDescription,
            ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(t1.StartedQty, 0), 0) AS NStartedQty,
            VendorDeliveryItem.ItemQtyReceived, VendorDeliveryItem.ItemQtyRejected, Vendor_Product.StandardQtyOfLot,
            Vendor_Product.StandardLotQtyOfBox
    FROM    VendorDeliveryItem
    INNER JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId
    INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
    LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId
    LEFT JOIN POItem ON VendorDeliveryItem.POItemId = POItem.POItemId
    LEFT JOIN Vendor ON Vendor.VendorId = VendorDeliveryItem.VendorId
    LEFT JOIN dbo.MIPOProduct p ON p.ProductId = Product.ProductId
    LEFT  JOIN Vendor_Product ON VendorDeliveryItem.VendorId = Vendor_Product.VendorId AND VendorDeliveryItem.ProductId = Vendor_Product.ProductId
    LEFT  JOIN (
                 SELECT SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
                 FROM   VendorDeliveryItemLot
                 WHERE  ISNULL(VendorDeliveryItemLot.IsCancel, 0) = 0
                 GROUP BY VendorDeliveryItemId
               ) AS t1 ON VendorDeliveryItem.VendorDeliveryItemId = t1.VendorDeliveryItemId
    WHERE   ( VendorDeliveryItem.VendorDeliveryItemId = @I_PKId ); 
			
    RETURN 0;

END;
