-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取用户组SysUserGroup的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysUserGroupMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     SysUserGroup.UserGroupName, SysUserGroup.UserGroupDescription, SysUserGroup.ApplicationId, SysApplication.ApplicationName, 
						  SysUserGroup.IsActivity
	FROM         SysUserGroup INNER JOIN
						  SysApplication ON SysUserGroup.ApplicationId = SysApplication.ApplicationId
	WHERE     (SysUserGroup.UserGroupId = @I_PKId)
END
