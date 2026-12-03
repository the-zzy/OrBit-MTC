 
CREATE PROCEDURE [dbo].[GetPurchaseOrder_ViewList] ---得到采购单号,设备开箱验货单使用
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	 
SELECT   PurchaseOrder.PurchaseOrderId, PurchaseOrder.PurchaseOrderNO+' '+ProductRoot.ProductName  AS PurchaseOrderNO1, 
                PurchaseOrderDetail.PurchaseProduct AS CheckOutOfEquipmentId, ProductRoot.ProductName AS EquipmentCode, 
                Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS EquipmentTypeNM, 
                PurchaseOrderDetail.PurchaseQty, Product.manufacturerInfor AS Manufacturer, 
                Vendor.VendorDescription AS vendorNM 
FROM      PurchaseOrderDetail INNER JOIN
                PurchaseOrder ON PurchaseOrderDetail.PurchaseOrderId = PurchaseOrder.PurchaseOrderId INNER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId ON 
                PurchaseOrderDetail.PurchaseProduct = Product.ProductId LEFT OUTER JOIN
                Vendor ON PurchaseOrder.VendorId = Vendor.VendorId
				WHERE PurchaseOrder.Closed ='1'  AND PurchaseOrder.CloseType='1.正常关闭' AND PurchaseOrder.KaiXiangFinish ='0'
			 

  RETURN 0
END
