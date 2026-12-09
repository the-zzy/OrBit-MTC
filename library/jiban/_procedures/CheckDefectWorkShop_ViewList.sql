
-- =============================================
-- Author:		<>
-- Create date: <2020.03.05>
-- Description:	<为元字段获取检验结果>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[CheckDefectWorkShop_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	
	SELECT 'SMT' AS WorkShop
	UNION all
    SELECT 'DIP' AS WorkShop
	
    

END;


