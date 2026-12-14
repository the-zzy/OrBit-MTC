


-- =============================================
-- Author:		<OrBit Team H.R.>
-- Create date: <2008.8.8>
-- Description:	保存Specification的数据，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[SpecificationSaveData]  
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
@I_Parameter nvarchar(100)='',			--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
@SpecificationName nvarchar(50)='',
@SpecificationRootId	char(12)='',
@SpecificationRevision	nvarchar(20)='',
@SpecificationDescription	nvarchar(1000)='',
@IsActivity	bit=1,
@IsDefaultSpecification	bit=1,
@SOPId char(12)='', 
@DynamicSOP nvarchar(100)='',
@SOPName nvarchar(100)='',
@MetadataId char(12)='',
@MetadataName nvarchar(100)='',
@HoldReasonGroupId char(12)='',
@HoldReasonGroupName nvarchar(100)='',
@LossReasonGroupId char(12)='',
@LossReasonGroupName nvarchar(100)='',
@ReworkReasonGroupId char(12)='',
@ReworkReasonGroupName nvarchar(100)='',
@MouldLossReasonGroupId char(12)='',
@MouldLossReasonGroupName nvarchar(100)='',
@DataCollectEvent  nvarchar(50)='',
@IsRework bit=0,
@IsIsolation bit=0,
@IsGroupStep  bit=0,
@IsCollectStep  bit=0,
@IsAssemblyStep  bit=0,
@IsCheckResource  bit=0,
@IsCheckUser  bit=0,
@ModifyDate datetime='',
@IsMetadataFlowStep bit=0,
@IsTestStep bit=0,
@IsPrintStep bit=0,
@IsDefectStep bit=0

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	--初始化一些变量

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @IsMetadataFlowStep =0
	if @I_PlugInCommand='MSPEC'
		set @IsMetadataFlowStep =1

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='Specification'
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select SpecificationRootId from SpecificationRoot where SpecificationName=@SpecificationName and SpecificationRootId != @SpecificationRootId)
	begin
		set @I_ReturnMessage='NamingConflicts'
		set @I_ExceptionFieldName='SpecificationName'
		return -1
	end

	if exists(select SpecificationId from Specification where SpecificationRevision=@SpecificationRevision and SpecificationId != @I_PKId
			And SpecificationRootId = @SpecificationRootId)
	begin
		set @I_ReturnMessage='NamingConflicts'
		set @I_ExceptionFieldName='SpecificationRevision'
		return -1
	end

	--所编辑的当前子项默认产品为真时，应保持为真
	declare @DefaultSpecification bit
	select @DefaultSpecification=IsDefaultSpecification from Specification where SpecificationId=@I_PKId
	if @DefaultSpecification =1 and @IsDefaultSpecification=0
	   set	@IsDefaultSpecification=1

	--当初次创建产品时，也应将子项默认产品置为真
	if @SpecificationRootId=''
		set	@IsDefaultSpecification=1

	if 	@IsDefaultSpecification=1
	begin
		begin tran		
			update Specification set 
					IsDefaultSpecification=0 
			where SpecificationRootId=@SpecificationRootId
		commit tran
		begin tran		
			update SpecificationRoot set 
					DefaultSpecificationId=@I_PKId 
			where SpecificationRootId=@SpecificationRootId
		commit tran	
	end

	--规则检查段结束

	--判断是否是新增的记录
	if not exists(select SpecificationId from Specification where SpecificationId=@I_PKId)
	begin		
		--判断是否要增加SpecificationRoot
		if @SpecificationRootId=''
		begin
			--申请主PK
			EXEC	[dbo].[SysGetObjectPKId]
					@ObjectName = 'SpecificationRoot',
					@PKID=@SpecificationRootId OUTPUT	

			Insert into SpecificationRoot (
					SpecificationRootId,
					SpecificationName,
					DefaultSpecificationId
					)
				values(
					@SpecificationRootId,
					@SpecificationName,
					@I_PKId
					)
		end

		--新增
		--执行主表的Insert
		Insert into Specification (
				SpecificationId,
				SpecificationRootId,
				SpecificationRevision,
				SpecificationDescription,
				IsActivity,
				IsDefaultSpecification,
				IsMetadataFlowStep,
				IsTestStep,
				IsRework,
				IsIsolation,
				IsGroupStep,
				IsCollectStep,
				IsAssemblyStep,
				IsPrintStep,
				IsDefectStep,
				IsCheckResource,
				IsCheckUser,
				ModifyDate,
				SOPId,
				DynamicSOP,
				MetadataId,
				HoldReasonGroupId,
				LossReasonGroupId,
				ReworkReasonGroupId,
				MouldLossReasonGroupId,
				DataCollectEvent
				) 
			values(
				@I_PKId,
				@SpecificationRootId,
				@SpecificationRevision,
				@SpecificationDescription,
				@IsActivity,
				@IsDefaultSpecification,
				@IsMetadataFlowStep,
				@IsTestStep,
				@IsRework,
				@IsIsolation,
				@IsGroupStep,
				@IsCollectStep,
				@IsAssemblyStep,
				@IsPrintStep,
				@IsDefectStep,
				@IsCheckResource,
				@IsCheckUser,
				GETDATE(),
				@SOPId,
				@DynamicSOP,
				@MetadataId,
				@HoldReasonGroupId,
				@LossReasonGroupId,
				@ReworkReasonGroupId,
				@MouldLossReasonGroupId,
				@DataCollectEvent
				)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'
      
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		if @I_SourcePKId<>''
		begin
			EXEC	@return_value = [dbo].[SpecificationCopyData]
			@I_ReturnMessage = @I_ReturnMessage OUTPUT,
			@I_PKId = @I_PKId,
			@I_SourcePKId = @I_SourcePKId

		set @ModifyType='Copy'
		end
	end
    else
	begin

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		--更新
		
		begin tran
			update SpecificationRoot set 
				SpecificationName=@SpecificationName
			where SpecificationRootId=@SpecificationRootId
		commit tran
		
		begin tran
			update WorkflowStep set 
				WorkflowStepName=@SpecificationName+' '+@SpecificationRevision
			where SpecificationId=@I_PKId
		commit tran

		begin tran
			update Specification set
				SpecificationRevision=@SpecificationRevision,
				SpecificationDescription=@SpecificationDescription,
				IsActivity=@IsActivity,
				IsDefaultSpecification=@IsDefaultSpecification,
				IsMetadataFlowStep=@IsMetadataFlowStep,
				IsRework=@IsRework,
				IsIsolation=@IsIsolation,
				IsGroupStep=@IsGroupStep,
				IsCollectStep=@IsCollectStep,
				IsAssemblyStep=@IsAssemblyStep,
				IsCheckResource=@IsCheckResource,
				IsCheckUser=@IsCheckUser,
				IsTestStep=@IsTestStep,
				IsPrintStep=@IsPrintStep,
				IsDefectStep=@IsDefectStep,
				ModifyDate=GETDATE(),
				SOPId=@SOPId,
				DynamicSOP=@DynamicSOP,
				MetadataId=@MetadataId,
				HoldReasonGroupId=@HoldReasonGroupId,
				LossReasonGroupId=@LossReasonGroupId,
				ReworkReasonGroupId=@ReworkReasonGroupId,
				MouldLossReasonGroupId=@MouldLossReasonGroupId,
				DataCollectEvent=@DataCollectEvent
			where SpecificationId = @I_PKId 
		 commit tran 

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


	--返回默认值ID
	declare @SpecificationId char(12)
	select @SpecificationId=SpecificationId from Specification where SpecificationRootId=@SpecificationRootId and 
			IsDefaultSpecification=1
	set @I_ReturnMessage=@SpecificationId
	return 0
    
END











