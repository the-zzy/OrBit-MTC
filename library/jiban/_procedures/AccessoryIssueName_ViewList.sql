

-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.01.07>
-- Description:	<发料单>
-- Rev:1.00
-- =============================================
CREATE   PROCEDURE [dbo].[AccessoryIssueName_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
	-- 发料单
    SELECT  a.AccessoryIssueName,a.SiteName,b.SiteId,a.AccessoryIssueId
    FROM    dbo.AccessoryIssue a ( NOLOCK )
	    LEFT JOIN dbo.Site b ON b.SiteName = a.SiteName
      WHERE a.UploadStatus <>'50'
    ORDER BY a.CreateDate DESC;
 
END;






