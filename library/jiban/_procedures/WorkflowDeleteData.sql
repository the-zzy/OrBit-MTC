


-- =============================================
-- Author:		<administrator>
-- Create date: <05 29 2009 11:07AM>
-- Description:	删除Workflow表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WorkflowDeleteData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	set @I_ReturnMessage='ServerMessage:不允许删除!'
	return -1
	
 	if ltrim(@I_PKid)='' 
	return 0
	declare @IsDefaultWorkflow bit
	declare @WorkflowRootId char(12)

	select @WorkflowRootId=WorkflowRootId from Workflow where WorkflowId=@I_PKid

	--获取删除前的记录	
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'Workflow',@I_PKId,@FieldsChanged output


    --判断如果删除的工作流在根下仅有一个，那么连根也删除
	declare @prodCount float
	select @prodCount=count(WorkflowId) from Workflow where WorkflowRootId=@WorkflowRootId
	if @prodCount=1
		set @I_ParentPKId='delete root'

		begin tran
			delete WorkflowPathSelector where WorkflowId=@WorkflowRootId
		Commit Tran

		begin tran
			delete WorkflowPath where WorkflowId=@WorkflowRootId
		Commit Tran

		begin tran
			delete WorkflowStep where WorkflowId=@WorkflowRootId
		Commit Tran

    --删除根及下层
	if @I_ParentPKId<>''
	begin
		--执行Delete
		begin tran
			delete Workflow where WorkflowRootId=@WorkflowRootId
		Commit Tran
		begin tran
			delete WorkflowRoot where WorkflowRootId=@WorkflowRootId
		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'Workflow',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end

	--删除非默认产品
	select @IsDefaultWorkflow=IsDefaultWorkflow from Workflow where WorkflowId=@I_PKid

	if @IsDefaultWorkflow=0
	begin
		--执行Delete
		begin tran
			delete Workflow where WorkflowId=@I_PKid
		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'Workflow',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end

	--如删除的是默认产品,则需要再指定一个默认产品.
	if @IsDefaultWorkflow=1
	begin
		declare @WorkflowId char(12)
		select @WorkflowId=WorkflowId from Workflow where WorkflowRootId = @WorkflowRootId 
				and IsDefaultWorkflow=0

		--重设默认产品
		begin tran
			update Workflow set IsDefaultWorkflow=1 where WorkflowId=@WorkflowId
		Commit Tran

		begin tran
			update WorkflowRoot set DefaultWorkflowId=@WorkflowId where WorkflowRootId = @WorkflowRootId
		Commit Tran

		--执行Delete
		begin tran
			delete Workflow where Workflowid=@I_PKid
		Commit Tran

		--将新的默认产品返回客户端
		set @I_ReturnMessage=@WorkflowId	

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'Workflow',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end

END



