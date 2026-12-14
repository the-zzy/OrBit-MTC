
-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2008.8.8>
-- Description:	<获插件可用清单>
-- Rev:1.00
-- =============================================
Create PROCEDURE [dbo].[OrDroidPlugin_ViewList]  
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	SET NOCOUNT ON;
	SELECT     OrDroidPluginId, OrDroidPluginCommand, OrDroidPluginName
	FROM         OrDroidPlugin
	ORDER BY OrDroidPluginCommand
END





