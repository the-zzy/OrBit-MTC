-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.20>
-- Description:	<获取Shift的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[ShiftMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     dbo.Shift.ShiftName, dbo.Shift.ShiftDescription, dbo.Shift.TimeFrom, dbo.Shift.TimeTo, dbo.Site.SiteId, dbo.Site.SiteName, dbo.Division.DivisionId, 
						  dbo.Division.DivisionName
	FROM         dbo.Site RIGHT OUTER JOIN
						  dbo.Shift ON dbo.Site.SiteId = dbo.Shift.SiteId LEFT OUTER JOIN
						  dbo.Division ON dbo.Shift.DivisionId = dbo.Division.DivisionId
	WHERE     (ShiftId = @I_PKId)
END
