 
CREATE PROCEDURE [dbo].[EquipmentSPECMainView] ---设备编码定义 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	 SELECT   Product.ProductId, ProductRoot.ProductName AS EquipmentNO, Product.ProductDescription AS EquipmentName, 
                Product.ProductDescription_1 AS EquipmentTYPENO, UOM.UOMName,Product.ProductDescription_2 AS configstr, Product.UsageUOMId, 
                ProductFamily.ProductFamilyName AS EquipmentFamily,Product.manufacturerInfor, ProductRoot.ProductFamilyId AS EquipmentFamilyId,
				ProductRoot.ProductRootId
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId
				WHERE Product.ProductId=@I_PKId


END







