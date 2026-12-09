-- =============================================
-- Author:		<1002873>
-- Create Date: <2023.07.29>
-- Description:	<巡检管控点列表>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[InspectionChild_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	
	SELECT InspectionConfigItemId AS InspectionChildId,
			CAST(ROW_NUMBER() OVER (ORDER BY InspectionConfigItemId) AS VARCHAR(3)) + '_' + ItemName AS InspectionChild,
			ItemName AS InspectionChildInfo
	FROM dbo.InspectionConfigItem
	WHERE ParentId = @QueryParameter
	
END




