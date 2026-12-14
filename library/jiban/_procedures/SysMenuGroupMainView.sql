-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysMenuGroup的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysMenuGroupMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     dbo.SysMenuGroup.MenuGroupId, dbo.SysMenuGroup.MenuGroupName, dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, 
						  dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8
	FROM         dbo.SysMenuGroup LEFT OUTER JOIN
						  dbo.SysText ON dbo.SysMenuGroup.MenuGroupId = dbo.SysText.TextModule
	where  dbo.SysMenuGroup.MenuGroupId=@I_PKId

END
