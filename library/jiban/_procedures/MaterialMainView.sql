

-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Material主显示字段>
-- =============================================
Create PROCEDURE [dbo].[MaterialMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT   
		Product.ProductId,
		[dbo].[RemoveZero](ProductRoot.ProductName) as ProductName,
		ProductRoot.ProductRootId, 
		Product.ProductRevision, 
		ProductRoot.ProductFamilyId, 
		ProductFamily.ProductFamilyName+' '+ProductFamily.ProductFamilyShortName as ProductFamilyName,
		Product.ProductDescription, 
		Product.IsDefaultProduct,Product.IsActivity,   
		Product.ProductTypeId, ProductType.ProductTypeName + ' ' + ProductType.ProductTypeDescription AS ProductType, 
		Product.UsageUOMId, UOM.UOMName AS UsageUOM, 
		Product.PurchaseUOMId, UOM_1.UOMName AS PurchaseUOM,Product.ModifyDate,
		WorkflowRoot.WorkflowName + ' ' + Workflow.WorkflowRevision AS WorkflowName, 
		Product.IsLock,
		Product.IsKD
	FROM      ProductRoot 
	LEFT JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId 
	LEFT OUTER JOIN ProductBarcode ON Product.ProductBarcodeId = ProductBarcode.ProductBarcodeId 
	LEFT OUTER JOIN ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId 
	LEFT OUTER JOIN UOM ON Product.UsageUOMId = UOM.UOMId 
	LEFT OUTER JOIN UOM AS UOM_1 ON Product.PurchaseUOMId = UOM_1.UOMId 
	LEFT OUTER JOIN Customer ON Product.CustomerId = Customer.CustomerId 
	LEFT OUTER JOIN ProductType ON Product.ProductTypeId = ProductType.ProductTypeId 
	LEFT OUTER JOIN BOM ON Product.BOMId = BOM.BOMId 
	LEFT OUTER JOIN Workflow ON Product.WorkflowId = Workflow.WorkflowId 
	LEFT OUTER JOIN WorkflowRoot ON Workflow.WorkflowRootId = WorkflowRoot.WorkflowRootId 
	LEFT OUTER JOIN BOMRoot ON BOM.BOMRootId = BOMRoot.BOMRootId
	WHERE  (Product.ProductId = @I_PKId)

	return 0
END


