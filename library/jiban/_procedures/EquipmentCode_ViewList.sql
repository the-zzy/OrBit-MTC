 
CREATE PROCEDURE [dbo].[EquipmentCode_ViewList] ---得到设备编码
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT   Product.ProductId AS CheckOutOfEquipmentId, ProductRoot.ProductName AS EquipmentCode, 
                Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS EquipmentTypeNM, 
                Product.manufacturerInfor AS Manufacturer, Vendor.VendorDescription AS vendornm, Vendor.VendorId
FROM      Vendor INNER JOIN
                VendorManufacturer ON Vendor.VendorId = VendorManufacturer.VendorId RIGHT OUTER JOIN
                Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId ON VendorManufacturer.MProductId = Product.ProductId
				WHERE ProductRoot.ProductFamilyId='PDF100000056'
				 

END

