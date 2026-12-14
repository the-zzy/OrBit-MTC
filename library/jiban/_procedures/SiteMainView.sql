-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Site的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SiteMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     
		dbo.Site.SiteName, 
		dbo.Site.IsActivity,
		dbo.Site.SiteDescription, 
		dbo.Factory.FactoryId, 
		dbo.Factory.FactoryName ,
		dbo.[Site].IsMoveSkip
	FROM  dbo.Site 
	LEFT OUTER JOIN dbo.Factory ON dbo.Site.FactoryId = dbo.Factory.FactoryId
	WHERE     (SiteId = @I_PKId)
END

