
-- =============================================
-- Author:		<administrator>
-- Create date: <12 10 2015  9:14AM>
-- Description:	为EquipmentMove创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentMoveMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT EquipmentMove.EquipmentMoveId,  EquipmentMove.EquipmentMVNO, EquipmentMove.EquipmentId, EquipmentMove.FromWorkshopId, 
                EquipmentMove.ToWorkShopId,
				ProductRoot.ProductName AS MoveEquipmentNO, Product.ProductDescription AS MoveEquipmentName, Product.ProductDescription_1 AS MoveEquipmentSpec,
				Equipment.FixedAssetNumber AS MoveEquipmentFix,Equipment.EquipmentNumber AS MoveEquipmentNumber , EquipmentMove.MoveResion, EquipmentMove.ResponsiblePerson, 
                Workshop.WorkshopNM AS FromWorkshopName, Workshop_1.WorkshopNM AS ToWorkshopName, 
				EquipmentMove.MoveDate, EquipmentMove.InstallDate           
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                EquipmentMove INNER JOIN
                Workshop ON EquipmentMove.FromWorkshopId = Workshop.WorkshopId INNER JOIN
                Workshop AS Workshop_1 ON EquipmentMove.ToWorkShopId = Workshop_1.WorkshopId INNER JOIN
                Equipment ON EquipmentMove.EquipmentId = Equipment.EquipmentId ON 
                Product.ProductId = Equipment.EquipmentNOId
			where EquipmentMoveId=@I_PKId
			return 0

END