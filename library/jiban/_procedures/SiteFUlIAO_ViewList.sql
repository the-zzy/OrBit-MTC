
-- =============================================
-- Author:		<OBit Team  Joey>
-- Create date: <2009.4.21>
-- Description:	<为元字段获取企业清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[SiteFUlIAO_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     SiteId, SiteName
	FROM         dbo.Site
    WHERE SiteName IN ('TV总装三车间','TV总装四车间','TV总装五车间')
 	Order by SiteName
END




