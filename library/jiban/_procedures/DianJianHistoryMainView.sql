 
CREATE PROCEDURE [dbo].[DianJianHistoryMainView] 
@I_PKId char(12)=''					--主键>>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	  
    SELECT   EquipmentCheckItem.CheckItem AS 'dd'
FROM      DeviceDianJianHst INNER JOIN
                EquipmentCheckItem ON DeviceDianJianHst.EquipmentCheckItemId = EquipmentCheckItem.EquipmentCheckItemId		 
				WHERE DeviceDianJianHst.EquipmentId =@I_PKId 
				RETURN 0 
END

