
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysUser_UserGroup的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysUser_UserGroup_UG_MainView]   
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     dbo.SysUser.UserName, dbo.SysUser.UserDescription, dbo.SysUser_UserGroup.UserId 
	FROM         dbo.SysUser_UserGroup INNER JOIN
						  dbo.SysUser ON dbo.SysUser_UserGroup.UserId = dbo.SysUser.UserId
	WHERE     (dbo.SysUser_UserGroup.User_UserGroupId = @I_PKId)
END

