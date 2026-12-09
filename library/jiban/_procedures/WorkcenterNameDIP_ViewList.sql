
-- =============================================
-- Author:		<Wang RT>
-- Create date: <2020.10.29>
-- Description:	<获取DIP线体清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[WorkcenterNameDIP_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
    SELECT  WorkcenterId, WorkcenterName
    FROM    dbo.Workcenter
    WHERE   LEFT(WorkcenterName, 1) = 'D'
	ORDER BY WorkcenterName

    RETURN 0;
END;




