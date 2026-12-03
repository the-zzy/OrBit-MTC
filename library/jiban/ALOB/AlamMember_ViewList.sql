

-- =============================================
 --                              <Nic>
-- =============================================
CREATE PROCEDURE [dbo].[AlamMember_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
    BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
        SELECT  SysUser.UserId AS MemberID, SysUser.UserName, SysUser.UserDescription, Division.DivisionName
        FROM    SysUser(NOLOCK)
        LEFT OUTER JOIN Division ON SysUser.DivisionId = Division.DivisionId
        WHERE   SysUser.Userstatus NOT LIKE N'%离职%'; 

    END;



