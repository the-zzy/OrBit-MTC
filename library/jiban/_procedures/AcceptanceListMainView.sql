
-- =============================================
-- Author:		<administrator>
-- Create date: <11 24 2015  8:56AM>
-- Description:	为AcceptanceList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AcceptanceListMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT   AcceptanceList.AcceptanceListNO, AcceptanceList.PurchaseOrderId, 
                PurchaseOrder.PurchaseOrderNO + ' ' + ProductRoot.ProductName AS PurchaseOrderNO1,
				 CheckOutOfTheBox.CheckOutOfTheBoxSN AS YanHuoDan, 
                ProductRoot.ProductName AS EquipmentNO, Product.ProductDescription AS EquipmentName, 
                Product.ProductDescription_1 AS EquipmentTypeNO, AcceptanceList.ManufacturingNumber, 
                AcceptanceList.InstallationLocation, AcceptanceList.InstallationDate, AcceptanceList.Recipient, 
                AcceptanceList.ContactPhone, AcceptanceList.Situation1, AcceptanceList.Situation2, AcceptanceList.Situation3, 
                AcceptanceList.Situation4, AcceptanceList.Orther, AcceptanceList.yangshouFile, AcceptanceList.AcceptanceEquipentId, 
               CheckOutOfTheBox.CheckOutOfTheBoxId AS YanHuoDanId
FROM      CheckOutOfTheBox RIGHT OUTER JOIN
                AcceptanceList INNER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId ON 
                AcceptanceList.AcceptanceEquipentId = Product.ProductId ON 
                CheckOutOfTheBox.CheckOutOfTheBoxId = AcceptanceList.YanHuoDanId LEFT OUTER JOIN
                PurchaseOrder ON AcceptanceList.PurchaseOrderId = PurchaseOrder.PurchaseOrderId
			where AcceptanceListId=@I_PKId
			return 0

END