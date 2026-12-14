-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取_SampleProjectTask导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[_SampleProjectTaskTreeView]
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
		SELECT     TOP (100) PERCENT dbo._SampleProjectTask.SampleProjectTaskId, dbo._SampleProjectTask.ProjectTaskName, 
							  dbo._SampleProjectTask.ProjectTaskSequence, dbo._SampleProjectMember.MemberName, dbo._SampleProjectTask.ProjectTaskDescription, 
							  dbo._SampleProjectTask.IsProjectTaskActivity
		FROM         dbo._SampleProjectTask LEFT OUTER JOIN
							  dbo._SampleProjectMember ON dbo._SampleProjectTask.ProjectTaskOwnerId = dbo._SampleProjectMember.SampleProjectMemberId
		WHERE     (dbo._SampleProjectTask.SampleProjectId = @I_ParentPKId)
		ORDER BY dbo._SampleProjectTask.ProjectTaskSequence
		return 0
	end

	if @I_PKId<>''
	begin
		SELECT     _SampleProjectTask.SampleProjectTaskId, _SampleProjectTask.ProjectTaskName, _SampleProjectTask.ProjectTaskSequence, 
							  _SampleProjectMember.MemberName, _SampleProjectTask.ProjectTaskDescription, _SampleProjectTask.IsProjectTaskActivity
		FROM         _SampleProjectTask INNER JOIN
							  _SampleProjectMember ON _SampleProjectTask.ProjectTaskOwnerId = _SampleProjectMember.SampleProjectMemberId
		WHERE     (_SampleProjectTask.SampleProjectTaskId = @I_PKId)
		return 0
	end

		SELECT     TOP (100) PERCENT dbo._SampleProjectTask.SampleProjectTaskId, dbo._SampleProject.ProjectName, dbo._SampleProjectTask.ProjectTaskName, 
							  dbo._SampleProjectTask.ProjectTaskSequence, dbo._SampleProjectMember.MemberName, dbo._SampleProjectTask.ProjectTaskDescription, 
							  dbo._SampleProjectTask.IsProjectTaskActivity
		FROM         dbo._SampleProjectTask INNER JOIN
							  dbo._SampleProject ON dbo._SampleProjectTask.SampleProjectId = dbo._SampleProject.SampleProjectId LEFT OUTER JOIN
							  dbo._SampleProjectMember ON dbo._SampleProjectTask.ProjectTaskOwnerId = dbo._SampleProjectMember.SampleProjectMemberId
		ORDER BY dbo._SampleProject.ProjectName, dbo._SampleProjectTask.ProjectTaskSequence
		return 0
END