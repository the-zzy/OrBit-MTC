-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.05.28>
-- Description:	<获取TestGroup清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE dbo.CanShaTestResult_ViewList 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--addyxy
	SELECT  'PASS' as TestResult
	UNION ALL
    SELECT  'FAIL' as TestResult--fail
	UNION ALL
    SELECT  'AOI无法拦截' as TestResult
	UNION ALL
    SELECT  '自动化无法拦截' as TestResult
	UNION ALL
    SELECT  'AI无法拦截' as TestResult
	


END





