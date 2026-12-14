

-- =============================================
-- Author:		<TV散件订单>
-- Create date: <2021-04-28>
-- Description:	<获取_SampleProject清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[TVKDOrderName_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT  BrazilMatIssueId,MatIssueNo
    FROM    dbo.BrazilMatIssue
	ORDER BY BrazilMatIssueId DESC 

END;







--SELECT * FROM dbo.BrazilMatIssue
--SELECT * FROM dbo.BrazilMatIssueItem
--SELECT * FROM dbo.BrazilMatIssueItemLot
--SELECT * FROM dbo.CKDPackingBox