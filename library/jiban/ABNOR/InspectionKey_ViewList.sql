-- =============================================
-- Author:		<1002873>
-- Create Date: <2023.07.28>
-- Description:	<巡检单号列表>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.InspectionKey_ViewList 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	

	SELECT c.ItemName AS InspectionKey, c.InspectionConfigItemId AS InspectionKeyId
	FROM dbo.InspectionRecord a 
	INNER JOIN dbo.InspectionConfig b ON a.InspectionType = b.InspectionType
	INNER JOIN dbo.InspectionConfigItem c ON b.InspectionConfigId = c.ParentId
	WHERE a.InspectionName = @QueryParameter;
	
END




