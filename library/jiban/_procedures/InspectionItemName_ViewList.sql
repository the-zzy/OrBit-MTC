-- =============================================
-- Author:		<1002950>
-- Create Date: <2024.05.22>
-- Description:	<首件检验项列表>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.InspectionItemName_ViewList
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--SELECT '11123'+@QueryParameter AS InspectionItemName

	SELECT QC_FAI_InsItemId AS QC_FAI_InsItemId, InspectionItemName AS InspectionItemName
	FROM dbo.QC_FAI_InsItem
	WHERE QC_FAI_InsId = @QueryParameter
	
END




