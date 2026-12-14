
-- =============================================
-- Author:		<OBit Team benson>
-- Create date: <2016.03.23>
-- Description:	<Yes Or NO>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[AssetObjecttype_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
    BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SELECT  '日点检' AS ObjectType,'D' AS typecode 
        UNION ALL									   
        SELECT  '周保养' AS ObjectType,'W' AS typecode 
	    UNION ALL									   
        SELECT  '月保养' AS ObjectType,'M' AS typecode 
		 UNION ALL									   
        SELECT  '季保养' AS ObjectType,'Q' AS typecode 
		 UNION ALL									   
        SELECT  '年保养' AS ObjectType,'Y' AS typecode 
        RETURN 0;									   

    END;


