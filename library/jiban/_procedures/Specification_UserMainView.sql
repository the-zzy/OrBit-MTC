




-- =============================================
-- Author:		<OrBit Team:Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Specification_User的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[Specification_UserMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT     Specification_User.UserId, a.UserName, a.UserDescription, dbo.fn_DecryptString(dbo.Specification_User.MetadataAccessList) 
                      AS AccessList, '(0)' as AccessCode
	FROM         Specification_User
	               INNER JOIN SysUser a ON Specification_User.UserId = a.UserId

	WHERE     (Specification_User.Specification_UserId = @I_PKId)
END





