
-- =============================================
-- Author:		<administrator>
-- Create date: <12 13 2015 10:17AM>
-- Description:	为VendorManufacturer创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorManufacturerMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   VendorManufacturer.VendorManufacturerId, VendorManufacturer.VendorId, VendorManufacturer.MProductId AS MProductCodeId, 
                ProductRoot.ProductName AS MProductCode, Product.ProductDescription AS MProductNM, Product.ProductDescription_1 AS MProductSPEC, 
                Product.ProductDescription_2 AS configstr,Product.manufacturerInfor AS manufacturerStr
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                VendorManufacturer ON Product.ProductId = VendorManufacturer.MProductId
			where VendorManufacturerId=@I_PKId
			return 0

END