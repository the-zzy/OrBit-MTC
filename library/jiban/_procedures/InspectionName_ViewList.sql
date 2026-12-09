-- =============================================
-- Author:		<1002873>
-- Create Date: <2023.07.28>
-- Description:	<巡检单号列表>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[InspectionName_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	/*SELECT '' AS InspectionName, '2199-01-01' AS CreateDate
	UNION all*/
	SELECT InspectionName, InspectionType, b.WorkcenterName, a.CreateDate 
	FROM InspectionRecord a 
	INNER JOIN dbo.Workcenter b ON a.WorkcenterId = b.WorkcenterId
	WHERE a.Status = 0
	ORDER BY a.CreateDate DESC
END




