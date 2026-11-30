-- =============================================
-- Author:		<LZH>
-- Create date: <2023.07.29>
-- Description:	<巡检结果列表>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[InspectionResult_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED


	SELECT  'PASS' as InspectionResult
	UNION ALL
    SELECT  'NG' as InspectionResult
    UNION ALL
    SELECT '/' AS InspectionResult

	


END






