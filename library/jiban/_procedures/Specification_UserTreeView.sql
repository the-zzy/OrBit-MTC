





-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取Specification_User导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[Specification_UserTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上8个变量为服务固定参数，必须在每一个TreeView过程中进行定义。
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
    if @I_ParentPKId<>''
	begin
		SELECT   Specification_User.Specification_UserId, SysUser.UserName, SysUser.UserDescription, 
                Division.DivisionName AS Division
FROM      SysUser LEFT OUTER JOIN
                Division ON SysUser.DivisionId = Division.DivisionId RIGHT OUTER JOIN
                Specification_User ON SysUser.UserId = Specification_User.UserId
		WHERE     (dbo.Specification_User.SpecificationId = @I_ParentPKId)
		ORDER BY dbo.SysUser.UserName
		return 0
	end

	if @I_PKId<>''
	begin
		SELECT   Specification_User.Specification_UserId, SysUser.UserName, SysUser.UserDescription, 
                Division.DivisionName AS Division
FROM      SysUser LEFT OUTER JOIN
                Division ON SysUser.DivisionId = Division.DivisionId RIGHT OUTER JOIN
                Specification_User ON SysUser.UserId = Specification_User.UserId
		WHERE     (dbo.Specification_User.Specification_UserId = @I_PKId)
		ORDER BY dbo.SysUser.UserName
		return 0
	end

		SELECT   Specification_User.Specification_UserId, SysUser.UserName, SysUser.UserDescription, 
                Division.DivisionName AS Division
FROM      SysUser LEFT OUTER JOIN
                Division ON SysUser.DivisionId = Division.DivisionId RIGHT OUTER JOIN
                Specification_User ON SysUser.UserId = Specification_User.UserId
		ORDER BY dbo.SysUser.UserName
		return 0


END






