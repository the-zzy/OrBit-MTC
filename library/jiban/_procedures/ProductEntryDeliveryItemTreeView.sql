
-- =============================================
-- Author:		<bill>
-- Create date: <03  6 2012 11:13AM>
-- Description:	为ProductEntryItem创建导航树视图
-- Revision: 1.00
-- 采购入库单
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductEntryDeliveryItemTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	
	if @I_ParentPKId <> ''
	begin
		SELECT ProductEntryItem.ProductEntryItemId, ProductEntryItem.ProductEntryId, ProductEntryItem.ProductId, ProductRoot.ProductName, ProductEntryItem.ItemQty, 
		ISNULL(ProductEntryItem.ItemQty - ISNULL(t1.StartedQty, 0), 0) AS NeedStartQty, UOM.UOMName, Vendor_Product.StandardQtyOfLot, 
		Vendor_Product.StandardLotQtyOfBox, ProductEntryItem.CreateDate, Product.ProductDescription
		FROM         ProductEntryItem INNER JOIN
		Product ON ProductEntryItem.ProductId = Product.ProductId INNER JOIN
		ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
		ProductEntry ON ProductEntryItem.ProductEntryId = ProductEntry.ProductEntryId LEFT OUTER JOIN
		Vendor_Product ON Product.ProductId = Vendor_Product.ProductId AND ProductEntry.VendorId = Vendor_Product.VendorId LEFT OUTER JOIN
		UOM ON Product.PurchaseUOMId = UOM.UOMId LEFT OUTER JOIN
		(SELECT     SUM(ISNULL(LotQty, 0)) AS StartedQty, ProductEntryItemId
		FROM          VendorDeliveryItemLot
		GROUP BY ProductEntryItemId) AS t1 ON ProductEntryItem.ProductEntryItemId = t1.ProductEntryItemId
		where ProductEntry.ProductEntryId = @I_ParentPKId
		return 0
	end
	--update后、insert后都调用此句
	SELECT ProductEntryItem.ProductEntryItemId, ProductEntryItem.ProductEntryId, ProductEntryItem.ProductId, ProductRoot.ProductName, ProductEntryItem.ItemQty, 
	ISNULL(ProductEntryItem.ItemQty - ISNULL(t1.StartedQty, 0), 0) AS NeedStartQty, UOM.UOMName, Vendor_Product.StandardQtyOfLot, 
	Vendor_Product.StandardLotQtyOfBox, ProductEntryItem.CreateDate, Product.ProductDescription
	FROM         ProductEntryItem INNER JOIN
	Product ON ProductEntryItem.ProductId = Product.ProductId INNER JOIN
	ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
	ProductEntry ON ProductEntryItem.ProductEntryId = ProductEntry.ProductEntryId LEFT OUTER JOIN
	Vendor_Product ON Product.ProductId = Vendor_Product.ProductId AND ProductEntry.VendorId = Vendor_Product.VendorId LEFT OUTER JOIN
	UOM ON Product.PurchaseUOMId = UOM.UOMId LEFT OUTER JOIN
	(SELECT     SUM(ISNULL(LotQty, 0)) AS StartedQty, ProductEntryItemId
	FROM          VendorDeliveryItemLot
	GROUP BY ProductEntryItemId) AS t1 ON ProductEntryItem.ProductEntryItemId = t1.ProductEntryItemId
	where ProductEntryItem.ProductEntryItemId = @I_PKId
	return 0
	 
END