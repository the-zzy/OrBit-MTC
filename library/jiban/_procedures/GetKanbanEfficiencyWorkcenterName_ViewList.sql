

-- =============================================
-- Author:		<FZP>
-- Create date: <2024.11.20>
-- Description:	<获取看板线体>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[GetKanbanEfficiencyWorkcenterName_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
	SELECT DISTINCT WorkcenterName FROM dbo.KanbanEfficiency
	
 
END;



