




-- =============================================
-- Author:		<OBit Team:Joey >
-- Create date: <2009.4.22>
-- Description:	<获取Shift_User导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[Shift_UserTreeView]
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
		SELECT     dbo.Shift_User.Shift_UserId,dbo.SysUser.UserName,dbo.SysUser.UserDescription
		FROM         dbo.SysUser RIGHT OUTER JOIN
							  dbo.Shift_User ON dbo.SysUser.UserId = dbo.Shift_User.UserId
		WHERE     (dbo.Shift_User.ShiftId = @I_ParentPKId)
		ORDER BY dbo.SysUser.UserName
		return 0
	end

	if @I_PKId<>''
	begin
		SELECT     dbo.Shift_User.Shift_UserId,dbo.SysUser.UserName,dbo.SysUser.UserDescription
		FROM         dbo.SysUser RIGHT OUTER JOIN
							  dbo.Shift_User ON dbo.SysUser.UserId = dbo.Shift_User.UserId
		WHERE     (dbo.Shift_User.Shift_UserId = @I_PKId)
		ORDER BY dbo.SysUser.UserName
		return 0
	end

		SELECT     dbo.Shift.ShiftId,dbo.Shift.ShiftName, dbo.Shift_User.Shift_UserId, dbo.SysUser.UserId, dbo.SysUser.UserName
		FROM         dbo.Shift INNER JOIN
							  dbo.Shift_User ON dbo.Shift.ShiftId = dbo.Shift_User.ShiftId LEFT OUTER JOIN
							  dbo.SysUser ON dbo.Shift_User.UserId = dbo.SysUser.UserId
        ORDER BY dbo.Shift.ShiftName
		return 0
END





