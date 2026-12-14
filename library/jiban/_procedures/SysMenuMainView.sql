






-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysMenu的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysMenuMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

SELECT     dbo.SysPlugIn.PluginCommand,  dbo.SysPlugIn.PluginName, dbo.SysMenu.MenuSequence,  dbo.SysMenu.PluginId,dbo.fn_DecryptString(dbo.SysMenu.AccessList) 
                      AS AccessList, '(0)' as AccessCode
FROM         dbo.SysMenu INNER JOIN
                      dbo.SysPlugIn ON dbo.SysMenu.PlugInId = dbo.SysPlugIn.PluginId
where MenuId=@I_PKId

END







