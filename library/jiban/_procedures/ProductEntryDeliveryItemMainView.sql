
-- =============================================
-- Author:		<bill>
-- Create date: <03  6 2012 11:13AM>
-- Description:	为ProductEntryItem创建主视图
-- Revision: 1.00
-- 采购入库单
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductEntryDeliveryItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT     ProductEntryItem.ProductEntryId, ProductEntryItem.ProductId, ProductRoot.ProductName, Product.ProductDescription, ProductEntryItem.ItemQty, 
	ISNULL(ProductEntryItem.ItemQty - ISNULL(t1.StartedQty, 0), 0) AS NeedStartQty, UOM.UOMName, Vendor_Product.StandardQtyOfLot, 
	Vendor_Product.StandardLotQtyOfBox
	FROM         ProductEntryItem INNER JOIN
	Product ON ProductEntryItem.ProductId = Product.ProductId INNER JOIN
	ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
	ProductEntry ON ProductEntryItem.ProductEntryId = ProductEntry.ProductEntryId LEFT OUTER JOIN
	Vendor_Product ON Product.ProductId = Vendor_Product.ProductId AND ProductEntry.VendorId = Vendor_Product.VendorId LEFT OUTER JOIN
	UOM ON Product.PurchaseUOMId = UOM.UOMId LEFT OUTER JOIN
	(SELECT     SUM(ISNULL(LotQty, 0)) AS StartedQty, ProductEntryItemId
	FROM          VendorDeliveryItemLot
	GROUP BY ProductEntryItemId) AS t1 ON ProductEntryItem.ProductEntryItemId = t1.ProductEntryItemId
	where ProductEntryItem.ProductEntryItemId=@I_PKId
	return 0

END