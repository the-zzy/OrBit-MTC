



-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<应用系统表主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SysApplicationMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT     SysApplication.ApplicationName, SysApplication.ApplicationDescription,  SysApplication.ApplicationType,SysApplication.IsActivity, SysApplication.ApplicationRev, 
						  SysApplication.CopyrightInfo, SysApplication.NavigationURL, SysApplication.HelpURL, 
						SysApplication.BackgroundImageName, SysApplication.BackgroundImageLayout,SysApplication.IsNavigationAutoOpen, 
						  SysApplication.IsNavigationNoToolbar, 
						  SysApplication.BackgroundImageName as BackgroundImage,
							SysApplication.IsUseOLAPQuery, 							
							SysApplication.OLAPServerName, 
							SysApplication.OLAPServerDBName, 
							SysApplication.OLAPServerDBUser,
							SysApplication.OLAPServerDBPassword,  							
							SysApplication.OLAPServerDBPassword as OLAPServerDBPasswordAgain, 
							SysText.Text1, SysText.Text2, SysText.Text3, SysText.Text4, SysText.Text5, SysText.Text6, SysText.Text7, 
						  SysText.Text8
	FROM         SysApplication LEFT OUTER JOIN
						  SysText ON SysApplication.ApplicationId = SysText.TextModule
	where ApplicationId=@I_PKId
END




