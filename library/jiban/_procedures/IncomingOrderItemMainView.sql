
-- =============================================
-- Author:		<benson>
-- Create date: <2016-04-22>
-- Description:	为IncomingOrderItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IncomingOrderItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.VendorDeliveryItemId, a.VendorId, e.VendorName + ' ' + e.VendorAbbr AS VendorName, b.ProductId,
            [dbo].[RemoveZero](b.prdname) AS ProductName,
            IIF(ISNULL(a.Vendor_ProductKey, '') = '', f.Vendor_ProductKey, a.Vendor_ProductKey) AS Vendor_ProductKey,
            a.ItemQtyDelivery, b.ProductDescription,
            ISNULL(a.ItemQtyDelivery - ISNULL(t1.StartedQty, 0), 0) AS NStartedQty, a.ItemQtyReceived, a.ItemQtyRejected,
            f.StandardQtyOfLot, f.StandardLotQtyOfBox
    FROM    dbo.VendorDeliveryItem a
    INNER JOIN dbo.Product b ON b.ProductId = a.ProductId
    LEFT JOIN dbo.PO c ON c.POId = a.POId
    LEFT JOIN dbo.POItem d ON d.POItemId = a.POItemId
    LEFT JOIN Vendor e ON e.VendorId = a.VendorId
    LEFT JOIN Vendor_Product f ON f.VendorId = a.VendorId AND f.ProductId = a.ProductId
    LEFT JOIN (
                SELECT  SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
                FROM    VendorDeliveryItemLot
                WHERE   ISNULL(VendorDeliveryItemLot.IsCancel, 0) = 0
                GROUP BY VendorDeliveryItemId
              ) AS t1 ON a.VendorDeliveryItemId = t1.VendorDeliveryItemId
    WHERE   ( a.VendorDeliveryItemId = @I_PKId ); 
			
    RETURN 0;

END;

