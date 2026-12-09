-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.5.27>
-- Description:	<获取掺沙实验工单>
-- =============================================
CREATE PROCEDURE dbo.getMOByCanShaTest_ViewList 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	
	SELECT
		DISTINCT
		CanShaTest.MOId,
		MOName
	FROM dbo.CanShaTest
	INNER JOIN dbo.MO ON MO.MOId = CanShaTest.MOId
	WHERE WorkcenterId = @QueryParameter
	AND TestResult = ''
	AND TestBeginDate > DATEADD(DAY,-2,GETDATE())


END




