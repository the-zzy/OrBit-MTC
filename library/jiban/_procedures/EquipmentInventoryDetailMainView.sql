
-- =============================================
-- Author:		<administrator>
-- Create date: <12 17 2015 11:38AM>
-- Description:	为EquipmentInventoryDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentInventoryDetailMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   EquipmentInventoryDetail.EquipmentInventoryDetailId, EquipmentInventoryDetail.EquipmentInventoryId, 
                ProductRoot.ProductName AS EquipmentNO
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                EquipmentInventoryDetail INNER JOIN
                Equipment ON EquipmentInventoryDetail.EquipmentId = Equipment.EquipmentId ON 
                Product.ProductId = Equipment.EquipmentNOId
			where EquipmentInventoryDetailId=@I_PKId
			return 0

END