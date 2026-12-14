

-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Product主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[KDMaterialMainView] 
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
		Product.ProductTypeId, 
		ProductType.ProductTypeName + ' ' + ProductType.ProductTypeDescription AS ProductType, 
		Product.UsageUOMId, 
		UOM.UOMName AS UsageUOM, 
		Product.PurchaseUOMId, 
		UOM_1.UOMName AS PurchaseUOM,
		Product.ModifyDate
	FROM      ProductRoot 
	LEFT JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId 
	LEFT OUTER JOIN ProductBarcode ON Product.ProductBarcodeId = ProductBarcode.ProductBarcodeId 
	LEFT OUTER JOIN ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId 
	LEFT OUTER JOIN UOM ON Product.UsageUOMId = UOM.UOMId 
	LEFT OUTER JOIN UOM AS UOM_1 ON Product.PurchaseUOMId = UOM_1.UOMId 
	LEFT OUTER JOIN ProductType ON Product.ProductTypeId = ProductType.ProductTypeId 
	WHERE  (Product.ProductId = @I_PKId)

	return 0
END


