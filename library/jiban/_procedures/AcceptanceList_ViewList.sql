 
 
CREATE PROCEDURE [dbo].[AcceptanceList_ViewList] ---得到设备编码 ,验收设备用
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT   Product.ProductId AS AcceptanceEquipentId, ProductRoot.ProductName AS EquipmentNO, 
                Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS EquipmentTypeNO 
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId
				WHERE ProductRoot.ProductFamilyId='PDF100000056'
				 

END

