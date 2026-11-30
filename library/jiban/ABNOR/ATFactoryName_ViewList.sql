

-- =============================================
-- Author:		<OBit Team  Andraw>
-- Create date: <2016.11.26>
-- Description:	<获取工厂编码>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[ATFactoryName_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    
    SELECT  'TV' AS 'FactoryName'
    UNION ALL
    SELECT  'AV' AS 'FactoryName';
	
    RETURN 0;

END;

