
-- =============================================
-- Author:		<administrator>
-- Create date: <12 16 2015  3:10PM>
-- Description:	为EquipmentInventory创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentInventoryMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT    EquipmentInventory.EquipmentInventoryId,EquipmentInventory.EquipmentInventorySN,
			 EquipmentInventory.DivisionId AS DivisionId, EquipmentInventory.CommentStr, 
                EquipmentInventory.WorkshopId,
				 Division.DivisionName AS DivisionNM, Workshop.WorkshopNM, 
				 EquipmentInventory.PlanStart, 
                EquipmentInventory.FinishDate
FROM      EquipmentInventory INNER JOIN
                Workshop ON EquipmentInventory.WorkshopId = Workshop.WorkshopId INNER JOIN
                Division ON EquipmentInventory.DivisionId = Division.DivisionId
			where EquipmentInventoryId=@I_PKId
			return 0

END