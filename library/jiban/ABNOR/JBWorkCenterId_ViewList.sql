-- =============================================
-- Author:		<1002873>
-- Create Date: <2023.07.28>
-- Description:	<SMT、DIP线体>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[JBWorkCenterId_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT WorkcenterId, WorkcenterName FROM 
	dbo.Workcenter 
	WHERE (LEFT(WorkcenterName,1) IN ('D','S') OR WorkTimeGroup = 'AI')
	AND IsActivity=1 
	AND LEN(WorkcenterName)=3
	ORDER BY WorkcenterName
END



