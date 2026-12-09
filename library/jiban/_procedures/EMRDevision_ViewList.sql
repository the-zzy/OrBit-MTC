
-- =============================================
-- Author:		<OBit Team benson>
-- Create date: <2016.03.23>
-- Description:	<Yes Or NO>
-- Rev:1.00
-- =============================================
Create PROCEDURE [dbo].[EMRDevision_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
    BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SELECT  '风行' AS devision
        UNION ALL
        SELECT  '兆驰' AS devision;
	
        RETURN 0;

    END;


