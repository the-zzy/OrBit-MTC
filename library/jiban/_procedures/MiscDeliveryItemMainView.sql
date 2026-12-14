
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-05>
-- Description:	为MiscDeliveryItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MiscDeliveryItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.VendorDeliveryId, Product.ProductId,
            Product.prdname AS ProductName, Vendor_Product.Vendor_ProductKey, Product.ProductDescription, '' AS poname, VendorDeliveryItem.ItemQtyDelivery,
            ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(t1.StartedQty, 0), 0) AS NStartedQty,
            VendorDeliveryItem.ItemQtyReceived, VendorDeliveryItem.ItemQtyRejected, Vendor_Product.StandardQtyOfLot,
            Vendor_Product.StandardLotQtyOfBox, dbo.VendorDeliveryItem.SapPostCode, VendorDeliveryItem.POId,
            VendorDeliveryItem.POItemId, Lgort
    FROM    VendorDeliveryItem
    INNER JOIN VendorDelivery ON VendorDelivery.VendorDeliveryId = VendorDeliveryItem.VendorDeliveryId
    INNER JOIN Product ON Product.ProductId = VendorDeliveryItem.ProductId
    LEFT OUTER JOIN Vendor_Product ON VendorDelivery.VendorId = Vendor_Product.VendorId AND VendorDeliveryItem.ProductId = Vendor_Product.ProductId
    LEFT OUTER JOIN (
                      SELECT    SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
                      FROM      VendorDeliveryItemLot
                      WHERE     ISNULL(VendorDeliveryItemLot.IsCancel, 0) = 0
                      GROUP BY  VendorDeliveryItemId
                    ) AS t1 ON VendorDeliveryItem.VendorDeliveryItemId = t1.VendorDeliveryItemId
    WHERE   ( VendorDeliveryItem.VendorDeliveryItemId = @I_PKId );
			
    RETURN 0;

END;

