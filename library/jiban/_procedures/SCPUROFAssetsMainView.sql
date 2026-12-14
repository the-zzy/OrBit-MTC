
-- =============================================
-- Author:		<administrator>
-- Create date: <11  8 2015 11:20AM>
-- Description:	为PUROFAssets创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SCPUROFAssetsMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	DECLARE @sumprice int
	SELECT @sumprice=ApplyQty*AboutPrice FROM dbo.PUROFAssets WHERE PUROFAssetsId =@I_PKId
	SELECT   PUROFAssets.PUROFAssetsId, PUROFAssets.ApplySN, PUROFAssets.ApplyEquipmentId, 
                ProductRoot.ProductName AS ApplyEquipment, Product.ProductDescription AS ApplyEquipmentName, 
                Product.ProductDescription_1 AS ApplyEquipmentType,Product.ProductDescription_2 AS Configure, UOM.UOMName, PUROFAssets.ApplyQty, 
                PUROFAssets.AboutPrice, @sumprice AS sumprice, PUROFAssets.UseInfo, PUROFAssets.DivisionCondition, 
                PUROFAssets.DivisionManagerContent
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                PUROFAssets ON Product.ProductId = PUROFAssets.ApplyEquipmentId INNER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId
			where PUROFAssetsId=@I_PKId
			return 0

END