
-- =============================================
-- Author:		<administrator>
-- Create date: <11 23 2015  9:24AM>
-- Description:	为CheckOutOfTheBox创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CheckOutOfTheBoxMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
SELECT   CheckOutOfTheBox.PurchaseOrderId, CheckOutOfTheBox.CheckOutOfTheBoxSN, CheckOutOfTheBox.SourceType, 
                PurchaseOrder.PurchaseOrderNO +' ' +ProductRoot.ProductName AS PurchaseOrderNO1, ProductRoot.ProductName AS EquipmentCode, 
                Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS EquipmentTypeNM, 
                Product.manufacturerInfor AS Manufacturer,CheckOutOfTheBox.vendorNM, CheckOutOfTheBox.ManufacturingNumber, 
                CheckOutOfTheBox.DateOfProduction, CheckOutOfTheBox.FactoryDate, CheckOutOfTheBox.OpeningDate, 
                FtpFile.FtpFileName AS attachment, CheckOutOfTheBox.CheckSection1, CheckOutOfTheBox.CheckSectionRemark1, 
                CheckOutOfTheBox.CheckSection2, CheckOutOfTheBox.CheckSectionRemark2, CheckOutOfTheBox.CheckSection3, 
                CheckOutOfTheBox.CheckSectionRemark3, CheckOutOfTheBox.CheckSection4, 
                CheckOutOfTheBox.CheckSectionRemark4, CheckOutOfTheBox.CheckSection5, 
                CheckOutOfTheBox.CheckSectionRemark5, CheckOutOfTheBox.DataName, CheckOutOfTheBox.Conclusion, 
                CheckOutOfTheBox.CheckOutOfTheBoxId, CheckOutOfTheBox.CheckOutOfEquipmentId
FROM      PurchaseOrder RIGHT OUTER JOIN
                CheckOutOfTheBox INNER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId ON 
                CheckOutOfTheBox.CheckOutOfEquipmentId = Product.ProductId ON 
                PurchaseOrder.PurchaseOrderId = CheckOutOfTheBox.PurchaseOrderId LEFT OUTER JOIN
                FtpFile ON CheckOutOfTheBox.attachment = FtpFile.FtpFileId
			where CheckOutOfTheBoxId=@I_PKId
			return 0

END