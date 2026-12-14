 
CREATE PROCEDURE [dbo].[GageAssetRegisterMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT   AssetRegister.AssetRegisterId, AssetRegister.AssetRegisterSN, ProductRoot.ProductName AS GageCodeNO, 
                Product.ProductDescription AS GageName, Product.ProductDescription_1 AS GageSpc,
				AssetRegister.AssetType AS AssetsType ,AssetRegister.ABCtype, AssetRegister.GageSerialNM,
                AssetRegister.EquipmentNO AS GageNumber, AssetRegister.AssetNumber, 
                AssetRegister.ProductId,   AssetRegister.BuyPirce, 
                AssetRegister.BuyDate,AssetRegister.MarkNumber ,AssetRegister.Maker, Workcenter.WorkcenterName AS userworkCenter, AssetRegister.WorkCenterId
FROM      AssetRegister INNER JOIN
                Product ON AssetRegister.ProductId = Product.ProductId INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId LEFT OUTER JOIN
                Workcenter ON AssetRegister.WorkCenterId = Workcenter.WorkcenterId
			where AssetRegisterId=@I_PKId
			return 0

END