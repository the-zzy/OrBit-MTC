
-- =============================================
-- Author:		<administrator>
-- Create date: <01 11 2016  9:00AM>
-- Description:	为AssetRegister创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AssetRegisterMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT  AssetRegister.AssetRegisterId, AssetRegister.AssetRegisterSN, ProductRoot.ProductName AS EquipmentCode, 
                Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS EquipmentSpc, 
                AssetRegister.EquipmentNO AS EquipmentNumber, AssetRegister.AssetNumber, AssetRegister.MarkNumber, 
                AssetRegister.ProductId, AssetRegister.WorkShopId, AssetRegister.ResponsibilityUser, AssetRegister.BuyPirce, 
                AssetRegister.BuyDate, Workshop.WorkshopNM AS userworkshop, AssetRegister.Locatioin
FROM      AssetRegister INNER JOIN
                Product ON AssetRegister.ProductId = Product.ProductId INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId LEFT OUTER JOIN
                Workshop ON AssetRegister.WorkShopId = Workshop.WorkshopId
			where AssetRegisterId=@I_PKId
			return 0

END