CREATE PROCEDURE [dbo].[CheckObj_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT '外观' AS CheckObj
	UNION ALL
    SELECT '功能' AS CheckObj
    UNION ALL
    SELECT '透锡率' AS CheckObj
    UNION ALL
    SELECT '目检' AS CheckObj
    UNION ALL
    SELECT '老化' AS CheckObj
END;

