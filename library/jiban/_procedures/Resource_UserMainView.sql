



-- =============================================
-- Author:		<OrBit Team:Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Resource_User的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[Resource_UserMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT     dbo.Resource_User.UserId, dbo.SysUser.UserName, dbo.SysUser.UserDescription
	FROM         dbo.SysUser RIGHT OUTER JOIN
						  dbo.Resource_User ON dbo.SysUser.UserId = dbo.Resource_User.UserId
WHERE     (dbo.Resource_User.Resource_UserId = @I_PKId)
END




