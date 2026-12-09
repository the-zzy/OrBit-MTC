 
 
CREATE PROCEDURE [dbo].[AssertEquipmentCode_ViewList] ---得到设备代码，AssetRegister元对象
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
 
 SELECT   product.productid, ProductRoot.ProductName AS EquipmentCode, Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS EquipmentSpc
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId
				WHERE ProductFamily.TotalTypeId ='URC1000000MV'
				 
 
END

 




