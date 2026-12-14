
-- =============================================
-- Author:		<administrator>
-- Create date: <11 17 2015 10:15AM>
-- Description:	为PurchaseOrderDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PurchaseOrderDetailMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT   PurchaseOrderDetail.PurchaseOrderDetailId, PurchaseOrderDetail.PurchaseOrderId, 
                PurchaseOrderDetail.PurchaseProduct AS PurchaseProductId, PUROFAssets.ApplySN AS purchaseRequisition, 
                ProductRoot.ProductName AS PurchaseProduct, Product.ProductDescription AS PurchaseProductNM, 
                Product.ProductDescription_1 AS PurchaseProductSPC, Product.ProductDescription_2 AS Configure, 
               PurchaseOrderDetail.UnitPrice, PurchaseOrderDetail.PurchaseQty,UOM.UOMName AS PurchaseUnit,  PurchaseOrderDetail.Remarks, 
                PUROFAssets.PUROFAssetsId AS purchaseRequisitionId
FROM      UOM RIGHT OUTER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                PurchaseOrderDetail ON Product.ProductId = PurchaseOrderDetail.PurchaseProduct ON 
                UOM.UOMId = Product.UsageUOMId LEFT OUTER JOIN
                Product AS Product_1 INNER JOIN
                PUROFAssets ON Product_1.ProductId = PUROFAssets.ApplyEquipmentId INNER JOIN
                ProductRoot AS ProductRoot_1 ON Product_1.ProductRootId = ProductRoot_1.ProductRootId ON 
                PurchaseOrderDetail.purchaseRequisitionId = PUROFAssets.PUROFAssetsId
			where PurchaseOrderDetailId=@I_PKId
			return 0

END