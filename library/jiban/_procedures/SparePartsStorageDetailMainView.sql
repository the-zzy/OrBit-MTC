
-- =============================================
-- Author:		<administrator>
-- Create date: <11 27 2015  9:30AM>
-- Description:	为SparePartsStorageDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SparePartsStorageDetailMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   SparePartsStorageDetail.SparePartsStorageDetailId, SparePartsStorageDetail.SparePartsStorageId, 
                SparePartsStorageDetail.SparePartsId, SpareParts.SparePartsCodeId, ProductRoot.ProductName AS PartsNO, 
                Product.ProductDescription AS PartsName, Product.ProductDescription_1 AS PartsSpec, UOM.UOMName AS PartsUnit, 
                SparePartsStorageDetail.Qty, SparePartsStorageDetail.VendorId, Vendor.VendorName AS vendor
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                SparePartsStorageDetail INNER JOIN
                SpareParts ON SparePartsStorageDetail.SparePartsId = SpareParts.SparePartsId ON 
                Product.ProductId = SpareParts.SparePartsCodeId LEFT OUTER JOIN
                Vendor ON SparePartsStorageDetail.VendorId = Vendor.VendorId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId
			where SparePartsStorageDetailId=@I_PKId
			return 0

END