
-- =============================================
-- Author:		<administrator>
-- Create date: <01  4 2016  3:29PM>
-- Description:	为GageLentDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageLentDetailMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT   GageLentDetail.GageLentDetailId, GageLentDetail.GageLentId, Equipment.EquipmentNumber AS GageCode, 
                Equipment.FixedAssetNumber AS gagefixa, Product.ProductDescription AS gagename, 
                Product.ProductDescription_1 AS gagemode, UOM.UOMName AS unit,dbo.Equipment.EquipmentId AS gageCodeId
FROM      Product INNER JOIN
                GageLentDetail INNER JOIN
                Equipment ON GageLentDetail.EquipmentId = Equipment.EquipmentId ON 
                Product.ProductId = Equipment.EquipmentNOId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId
			where GageLentDetailId=@I_PKId
			return 0

END