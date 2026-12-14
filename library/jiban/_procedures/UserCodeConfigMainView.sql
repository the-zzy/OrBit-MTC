

-- =============================================
-- Author:		<Zheng WeiBin>
-- Create date: <2023.01.07>
-- Description:	<通用配置>
-- =============================================
CREATE PROCEDURE [dbo].[UserCodeConfigMainView] 
@I_PKId CHAR(12) = ''					--主键>>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

   -- SELECT  UserCode.UserCodeName, UserCode.UserCodeDescription, 
			--UserCode.ParentUserCodeId, UserCode.Divisionid,
   --         SysUser.UserName
   -- FROM    UserCode
   -- LEFT OUTER JOIN SysUser ON UserCode.Divisionid = SysUser.DivisionId
   -- WHERE   UserCodeId = @I_PKId;

   SELECT  UserCode.UserCodeName, UserCode.UserCodeDescription, 
			UserCode.ParentUserCodeId
    FROM    UserCode
    WHERE   UserCodeId = @I_PKId;
	RETURN 0
END;



