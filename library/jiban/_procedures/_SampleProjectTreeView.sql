-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取_SampleProject导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[_SampleProjectTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED


	if @I_PKId<>''
	begin
			SELECT     SampleProjectId, ProjectName,WorkflowStatus 
			FROM         _SampleProject
			where SampleProjectId=@I_PKId

			return 0
	end
			
			if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			begin
				set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
				SELECT   COUNT(dbo._SampleProject.SampleProjectId) AS SampleProjectId
						FROM      dbo._SampleProject INNER JOIN
						dbo.WorkflowStep ON dbo._SampleProject.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
						dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo._SampleProject.WorkflowStepId =@I_Parameter 				

				return 0
			end
			
			if ltrim(@I_Parameter)<>''
			begin
				SELECT  dbo._SampleProject.SampleProjectId, dbo._SampleProject.ProjectName,WorkflowStatus 
						FROM         dbo._SampleProject INNER JOIN
						  dbo.WorkflowStep ON dbo._SampleProject.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
						  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo._SampleProject.WorkflowStepId =@I_Parameter
						ORDER BY dbo._SampleProject.ProjectName
			
				return 0
			end 

			SELECT  dbo._SampleProject.SampleProjectId, dbo._SampleProject.ProjectName,WorkflowStatus 
					FROM         dbo._SampleProject 
					ORDER BY dbo._SampleProject.ProjectName
			
			return 0
END