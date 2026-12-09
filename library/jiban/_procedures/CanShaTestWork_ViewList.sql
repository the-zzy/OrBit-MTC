-- =============================================
-- Author:		<1003076>
-- Create date: <2025.08.18>
-- Description:	<获取TestWork清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE dbo.CanShaTestWork_ViewList 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--addyxy
	SELECT  '炉前AOI' as TestWork
	UNION ALL
    SELECT  '压件' as TestWork
	UNION ALL
    SELECT  '炉后AOI' as TestWork
	UNION ALL
    SELECT  '执锡' as TestWork
		UNION ALL
    SELECT  '取套模' as TestWork
	UNION ALL
    SELECT  '自动化' as TestWork
		UNION ALL
    SELECT  '装车' as TestWork
	UNION ALL
    SELECT  '老化' as TestWork
	


END





