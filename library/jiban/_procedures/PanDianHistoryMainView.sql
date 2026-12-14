 
CREATE PROCEDURE [dbo].[PanDianHistoryMainView] 
@I_PKId char(12)=''					--主键>>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT   
                EquipmentInventory.EquipmentInventorySN AS 's'
FROM      PanDianResult INNER JOIN
                EquipmentInventory ON 
                PanDianResult.EquipmentInventoryId = EquipmentInventory.EquipmentInventoryId LEFT OUTER JOIN
                Resource ON PanDianResult.ResourceId = Resource.ResourceId
				WHERE PanDianResult.PanDianResultId =@I_PKId 
END

