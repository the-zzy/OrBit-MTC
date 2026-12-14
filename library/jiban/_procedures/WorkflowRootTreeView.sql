

-- =============================================
-- Author:		<administrator>
-- Create date: <05 29 2009 11:07AM>
-- Description:	为Workflow创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WorkflowRootTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	if @I_PKId<>''
	begin
			SELECT     TOP (100) PERCENT DefaultWorkflowId AS WorkflowId, WorkflowRootId, WorkflowName
			FROM         dbo.WorkflowRoot
			WHERE     (DefaultWorkflowId = @I_PKId) 
			ORDER BY WorkflowName
			   return 0

	end

	--清理孤儿数据
	if exists(select top 1 WorkflowId from Workflow where 
			WorkflowRootId not in (select WorkflowRootId from WorkflowRoot))
	begin
		begin tran
			delete from Workflow where 
			WorkflowRootId not in (select WorkflowRootId from WorkflowRoot)
		commit tran
	end

	if @I_PlugInCommand='MWKF'
	begin
		SELECT DISTINCT dbo.WorkflowRoot.DefaultWorkflowId AS WorkflowId, dbo.WorkflowRoot.WorkflowRootId, dbo.WorkflowRoot.WorkflowName
			FROM         dbo.WorkflowRoot 
				INNER JOIN	  dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId
			WHERE     (dbo.Workflow.IsMetadataFlow = 1 and Workflow.IsActivity=1)
			ORDER BY dbo.WorkflowRoot.WorkflowName
						
		return 0
	end

	if @I_PlugInCommand='WKF'
	begin
		SELECT DISTINCT dbo.WorkflowRoot.DefaultWorkflowId AS WorkflowId, dbo.WorkflowRoot.WorkflowRootId, dbo.WorkflowRoot.WorkflowName
			FROM         dbo.WorkflowRoot INNER JOIN
									dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId 
			WHERE     (dbo.Workflow.IsMetadataFlow is null or dbo.Workflow.IsMetadataFlow = 0)  and Workflow.IsActivity=1
			ORDER BY dbo.WorkflowRoot.WorkflowName
						
		return 0
			
	END
    if @I_PlugInCommand='WKFDI'
	begin
		SELECT DISTINCT dbo.WorkflowRoot.DefaultWorkflowId AS WorkflowId, dbo.WorkflowRoot.WorkflowRootId, dbo.WorkflowRoot.WorkflowName
			FROM         dbo.WorkflowRoot INNER JOIN
									dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId 
			WHERE     (dbo.Workflow.IsMetadataFlow is null or dbo.Workflow.IsMetadataFlow = 0)  and Workflow.IsActivity=1
			    AND  left(WorkflowRoot.WorkflowName,2)  NOT IN('AV','TV')
			ORDER BY dbo.WorkflowRoot.WorkflowName
						
		return 0
			
	end
	if @I_PlugInCommand='WKFA'
	begin
		SELECT DISTINCT dbo.WorkflowRoot.DefaultWorkflowId AS WorkflowId, dbo.WorkflowRoot.WorkflowRootId, dbo.WorkflowRoot.WorkflowName,IsActivity
			FROM         dbo.WorkflowRoot 
			INNER JOIN	  dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId --and dbo.Workflow.WorkflowType='成品'
			WHERE (dbo.Workflow.IsMetadataFlow is null or dbo.Workflow.IsMetadataFlow = 0) and left(WorkflowRoot.WorkflowName,2)='AV'
				-- and Workflow.IsActivity=1
			ORDER BY dbo.WorkflowRoot.WorkflowName
						
		return 0
			
	end

	if @I_PlugInCommand='WKFT'
	begin
		--select UserId from SysUser where UserName='gc3032'
		--select WorkflowRootId from WorkflowRoot where WorkflowName='TV 总装流程(散件屏模组*不绑定附件)'
		 if @I_OrBitUserId in ('SUR1000003IJ','SUR1000003II','SUR1000003NE')
		 begin
			SELECT DISTINCT dbo.WorkflowRoot.DefaultWorkflowId AS WorkflowId, dbo.WorkflowRoot.WorkflowRootId, dbo.WorkflowRoot.WorkflowName
			FROM         dbo.WorkflowRoot INNER JOIN
									dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId 
			WHERE  (dbo.Workflow.IsMetadataFlow is null or dbo.Workflow.IsMetadataFlow = 0) and left(WorkflowRoot.WorkflowName,2)='TV'
				 and Workflow.IsActivity=1
			--ORDER BY dbo.WorkflowRoot.WorkflowName
			union all
			SELECT DISTINCT dbo.WorkflowRoot.DefaultWorkflowId AS WorkflowId, dbo.WorkflowRoot.WorkflowRootId, dbo.WorkflowRoot.WorkflowName
			FROM         dbo.WorkflowRoot INNER JOIN
									dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId 
			WHERE  (dbo.Workflow.IsMetadataFlow is null or dbo.Workflow.IsMetadataFlow = 0) and left(WorkflowRoot.WorkflowName,2)='TV'
				and WorkflowRoot.WorkflowRootId in ('WFR10000004J','WFR10000004I') and Workflow.IsActivity=0
			ORDER BY dbo.WorkflowRoot.WorkflowName
			return 0
		 end

		SELECT DISTINCT dbo.WorkflowRoot.DefaultWorkflowId AS WorkflowId, dbo.WorkflowRoot.WorkflowRootId, dbo.WorkflowRoot.WorkflowName
			FROM         dbo.WorkflowRoot INNER JOIN
									dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId 
			WHERE  (dbo.Workflow.IsMetadataFlow is null or dbo.Workflow.IsMetadataFlow = 0) and left(WorkflowRoot.WorkflowName,2)='TV'
				 and Workflow.IsActivity=1
			ORDER BY dbo.WorkflowRoot.WorkflowName
			
		return 0
			
	end

	return 0

			
END


