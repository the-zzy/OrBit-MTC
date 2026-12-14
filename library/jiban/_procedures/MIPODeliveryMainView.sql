
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为VendorDeliveryItemLot创建主视图
-- =============================================
CREATE   PROCEDURE [dbo].[MIPODeliveryMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
    SELECT  a.VendorDeliveryItemId, b.VendorDeliveryName, a.LineSequence, q.POName, c.ItemSequence,
            d.prdname AS productname, a.ItemQtyDelivery, a.ItemQtyReceived, a.ItemQtyRejected, ta.deliveryqty,
            a.ItemQtyDelivery - ISNULL(ta.deliveryqty, 0) AS NStartedQty, d.ProductDescription,
            a.SrmHeadid AS XMDeliveryName, a.SrmLineID AS XMDeliveryLine
    FROM    VendorDeliveryItem a
    INNER JOIN dbo.VendorDelivery b ON b.VendorDeliveryId = a.VendorDeliveryId
    LEFT JOIN POItem c ON c.POItemId = a.POItemId
    LEFT JOIN PO q ON q.POId = c.POId
    INNER JOIN Product d ON d.ProductId = a.ProductId
    LEFT JOIN (
                SELECT  VendorDeliveryItemId, SUM(LotQty) AS deliveryqty
                FROM    dbo.VendorDeliveryItemLot
                WHERE   VendorDeliveryItemId = @I_PKId AND ISNULL(IsCancel, 0) <> 1
                GROUP BY VendorDeliveryItemId
              ) AS ta ON ta.VendorDeliveryItemId = a.VendorDeliveryItemId
    WHERE   a.VendorDeliveryItemId = @I_PKId;
    RETURN 0;

END;




