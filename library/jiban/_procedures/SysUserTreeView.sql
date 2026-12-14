
-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取SysUser用户导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[SysUserTreeView]  
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

 	if @I_PKId<>''
	begin	
		SELECT   
			SysUser.UserId,
			Division.DivisionName,
			SysUser.UserName,
			SysUser.UserDescription,
			Workcenter.WorkcenterDescription,
			FactoryName,
			IsActivity=case SysUser.IsActivity when 1 then '激活' else  '已停用' end
		FROM      SysUser
		left JOIN  Division ON Division.DivisionId = SysUser.DivisionId  
		left JOIN  Workcenter ON Workcenter.WorkcenterId = SysUser.WorkcenterId
		LEFT JOIN dbo.Factory ON Factory.FactoryId = SysUser.FactoryId
		WHERE     UserId=@I_PKId
		ORDER BY UserName

		return 0
	end
	
	SELECT   
		SysUser.UserId,
		Division.DivisionName,
		SysUser.UserName,
		SysUser.UserDescription,
		FactoryName,
		Workcenter.WorkcenterDescription,
		IsActivity=case SysUser.IsActivity when 1 then '激活' else  '已停用' END
	FROM      SysUser
	left JOIN  Division ON Division.DivisionId = SysUser.DivisionId  
	left JOIN  Workcenter ON Workcenter.WorkcenterId = SysUser.WorkcenterId
	LEFT JOIN dbo.Factory ON Factory.FactoryId = SysUser.FactoryId
	where IsCancel=0
	ORDER BY IsActivity,IsAdmin,SysUser.DivisionId,UserName

	return 0
END



