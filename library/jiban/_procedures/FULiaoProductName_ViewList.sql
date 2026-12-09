


-- =============================================
-- Author:		<1001815>
-- Create date: <2019.01.08>
-- Description:	<获取料号信息>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[FULiaoProductName_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	SELECT e.ProductName ,d.ProductId FROM dbo.AccessoryIssue a INNER JOIN dbo.AccessoryIssueItem b ON
    a.AccessoryIssueId=b.AccessoryIssueId 
	INNER JOIN dbo.MOItem c ON c.MOId = b.MOId INNER
	JOIN dbo.Product d ON d.ProductId=c.ProductId
	INNER JOIN dbo.ProductRoot e ON e.ProductRootId = d.ProductRootId
	INNER JOIN IQCMatType k ON e.ProductName like k.MatType+'%'
	WHERE a.AccessoryIssueName=@QueryParameter
	AND k.IsAccessories=1


	--SELECT * FROM IQCMatType WHERE IsAccessories=1

END;









