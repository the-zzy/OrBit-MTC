-- =============================================
-- Author:		<FZP
-- Create Date: <2025.03.10>
-- Description:	<查询SMT制程>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_InspectionSMTRecordItem
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT InspectionConfigItemId AS InspectionItemId,'SMT制程' AS InspectionItem, 
	ItemName AS InspectionChild,ItemName AS InspectionChildInfo
	FROM dbo.InspectionConfigItem
	WHERE InspectionConfigItemId='IPCI0000044N'
	
END




