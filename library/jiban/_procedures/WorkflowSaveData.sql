


-- =============================================
-- Author:		<administrator>
-- Create date: <05 29 2009 11:07AM>
-- Description:	为Workflow创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WorkflowSaveData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@WorkflowName nvarchar(100)='',
@WorkflowRootId	char(12)='',
@WorkflowRevision	nvarchar(20)='',
@WorkflowDescription nvarchar(50)='',
@IsActivity	bit=1,
@IsDefaultWorkflow	bit=1,
@IsMetadataFlow	bit=0,
@CreateUserId char(12) = '',
@WorkflowCreateUserName nvarchar(50) = '',
@ModifyDate datetime='',
@CreateDate datetime = '',
@WorkflowType nvarchar(50)=''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='Workflow'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	set @IsMetadataFlow =0
	if @I_PlugInCommand='MWKF'
		set @IsMetadataFlow =1
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select WorkflowRootId from WorkflowRoot where WorkflowName=@WorkflowName and WorkflowRootId != @WorkflowRootId)
	begin
		set @I_ReturnMessage='NamingConflicts'
		set @I_ExceptionFieldName='WorkflowName'
		return -1
	end

	if exists(select WorkflowId from Workflow where WorkflowRevision=@WorkflowRevision and WorkflowId != @I_PKId
		And WorkflowRootId = @WorkflowRootId)
	begin
		set @I_ReturnMessage='NamingConflicts'
		set @I_ExceptionFieldName='WorkflowRevision'
		return -1
	end

	--所编辑的当前子项默认工作流为真时，应保持为真
	declare @DefaultWorkflow bit
	select @DefaultWorkflow=IsDefaultWorkflow from Workflow where WorkflowId=@I_PKId
	if @DefaultWorkflow =1 and @IsDefaultWorkflow=0
	   set	@IsDefaultWorkflow=1

	--当初次创建工作流时，也应将子项默认工作流置为真
	if @WorkflowRootId=''
		set	@IsDefaultWorkflow=1

	if 	@IsDefaultWorkflow=1
	begin	
		update Workflow set 
			IsDefaultWorkflow=0 
		where WorkflowRootId=@WorkflowRootId
	
		update WorkflowRoot set 
			DefaultWorkflowId=@I_PKId 
		where WorkflowRootId=@WorkflowRootId
	end

	--判断是否是新增的记录
	if not exists(select WorkflowId from Workflow where WorkflowId=@I_PKId)
	begin		
		--判断是否要增加WorkflowRoot
		if @WorkflowRootId=''
		begin
			--申请主PK
			EXEC	[dbo].[SysGetObjectPKId]
					@ObjectName = 'WorkflowRoot',
					@PKID=@WorkflowRootId OUTPUT	

			Insert into WorkflowRoot (
					WorkflowRootId,
					WorkflowName,
					DefaultWorkflowId,
					CreateUserId
					)
					values(
					@WorkflowRootId,
					@WorkflowName,
					@I_PKId,
					@I_OrBitUserId
					)
		end

		--新增
		--执行主表的Insert
		Insert into Workflow (
				WorkflowId,
				WorkflowRootId,
				WorkflowRevision,
				WorkflowDescription,
				IsActivity,
				IsDefaultWorkflow,
				IsMetadataFlow,
				WorkflowType,
				ModifyDate,
				CreateUserId
				) 
				values(
				@I_PKId,
				@WorkflowRootId,
				@WorkflowRevision,
				@WorkflowDescription,
				@IsActivity,
				@IsDefaultWorkflow,
				@IsMetadataFlow,
				@WorkflowType,
				GETDATE(),
				@I_OrBitUserId
				)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'


		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		if @I_SourcePKId<>''
		begin
		EXEC	@return_value = [dbo].[WorkflowCopyData]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@I_PKId = @I_PKId,
				@I_SourcePKId = @I_SourcePKId
			
				set @ModifyType='Copy'
		end

	end
    else
	begin

	   --更新
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		update WorkflowRoot set 
			WorkflowName=@WorkflowName
		where WorkflowRootId=@WorkflowRootId

		update Workflow set
			WorkflowRevision=@WorkflowRevision,
			WorkflowDescription=@WorkflowDescription,
			IsActivity=@IsActivity,
			IsMetadataFlow=@IsMetadataFlow,
			WorkflowType=@WorkflowType,
			ModifyDate=GETDATE(),
			IsDefaultWorkflow=@IsDefaultWorkflow
		where WorkflowId = @I_PKId 

		set @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

	--最后将所做的修改写入修改历史中
	if @FieldsChanged<>''	
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = @ModifyObject,
			@TablePKId = @I_PKId ,
			@ModifyType = @ModifyType,
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged


	--返回默认值产品ID
	declare @WorkflowId char(12)
	select @WorkflowId=WorkflowId from Workflow where WorkflowRootId=@WorkflowRootId and 
			IsDefaultWorkflow=1
	set @I_ReturnMessage=@WorkflowId

	return 0

END

