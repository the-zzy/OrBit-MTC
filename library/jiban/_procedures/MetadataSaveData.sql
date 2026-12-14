

-- =============================================
-- Author:		<OrBit Team H.R.>
-- Create date: <2008.8.8>
-- Description:	保存元对象表的数据，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[MetadataSaveData] 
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
--      否则会导致因在更新时为参数不找到出前台程序报错。

@MetadataName nvarchar(100)='',
@MetadataMajorVersion nvarchar(200)='',
@MetadataMinorVersion int=0,
@IsActivity bit=1,
@IsFullReadOnly bit=0,
@IsTreeViewStyle bit=0,
@IsMergeSameCell bit=0,
@TreeViewMargedField nvarchar(200)='',
@ObjectId char(12)='',
@IsMultiPageSupport bit=0,
@ObjectName char(12)= '',
@TreeView nvarchar(100)='',
@SubTreeView nvarchar(100)='',
@TreeViewColorControl nvarchar(100)='',
@MainSave nvarchar(100)='',
@MainView nvarchar(100)='',
@MainDelete nvarchar(100)='',
@IsEnterKeySupport  bit=1,
@IsShowModifyHistory  bit=1,
@ParentMetaDataId  char(12)='',
@ParentMetadataName nvarchar(100)='',
@TreeWidth int =0,
@TreeColumnCount Int = 0,
@Text1 nvarchar(100)='',
@Text2 nvarchar(100)='',
@Text3 nvarchar(100)='',
@Text4 nvarchar(100)='',
@Text5 nvarchar(100)='',
@Text6 nvarchar(100)='',
@Text7 nvarchar(100)='',
@Text8 nvarchar(100)='',
@FilterField  nvarchar(50)='',
@Sequence varchar(5)='',
@IsRunObjectScript bit=0,
@ScriptImportDll nvarchar(500)=''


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

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='SysMetadata'
	set @ModifyType =''

	if rtrim(ltrim(@FilterField))=''
		set @FilterField=null
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select MetadataName from SysMetadata where MetadataName=@MetadataName and MetadataId != @I_PKId)
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='MetadataName'
			return -1
		end

	if @ParentMetaDataId=@I_PKId
		begin
			set @I_ReturnMessage='The parent metata can not to be itself'
			set @I_ExceptionFieldName='ParentMetadataName'
			return -1
		end
	
	if @TreeView<>''
		begin
		EXEC	@return_value = [dbo].[MetadataSaveRuleCheckDataSource]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@CheckType = 0,
				@TreeViewName = @TreeView
		if @return_value=-1
		begin
			EXEC	[dbo].[SysGetUIText]
					@Module = N'TreeView Parameter incorrect',
					@LanguageId = @I_LanguageId,
					@Text = @S_ReturnMessage OUTPUT
			set @I_ReturnMessage='ServerMessage:' + @S_ReturnMessage + @I_ReturnMessage
			set @I_ExceptionFieldName='TreeView'
			return -1		
		end
		end

	if @SubTreeView<>''
		begin
		EXEC	@return_value = [dbo].[MetadataSaveRuleCheckDataSource]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@CheckType = 0,
				@TreeViewName = @SubTreeView
		if @return_value=-1
		begin
			
			EXEC	[dbo].[SysGetUIText]
					@Module = N'TreeView Parameter incorrect',
					@LanguageId = @I_LanguageId,
					@Text = @S_ReturnMessage OUTPUT
			set @I_ReturnMessage='ServerMessage:' + @S_ReturnMessage + @I_ReturnMessage
			set @I_ExceptionFieldName='SubTreeView'
			return -1		
		end
		end

	if @MainView<>''
		begin
		EXEC	@return_value = [dbo].[MetadataSaveRuleCheckDataSource]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@CheckType = 1,
				@MainViewName = @MainView
		if @return_value=-1
		begin
			EXEC	[dbo].[SysGetUIText]
					@Module = N'MainView Parameter incorrect',
					@LanguageId = @I_LanguageId,
					@Text = @S_ReturnMessage OUTPUT
			set @I_ReturnMessage='ServerMessage:' + @S_ReturnMessage + @I_ReturnMessage
			set @I_ExceptionFieldName='MainView'
			return -1		
		end
		end

	if @MainSave<>''
		begin
		EXEC	@return_value = [dbo].[MetadataSaveRuleCheckDataSource]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@CheckType = 2,
				@SaveDataName = @MainSave
		if @return_value=-1
		begin
			EXEC	[dbo].[SysGetUIText]
					@Module = N'MainSave Parameter incorrect',
					@LanguageId = @I_LanguageId,
					@Text = @S_ReturnMessage OUTPUT
			set @I_ReturnMessage='ServerMessage:' + @S_ReturnMessage + @I_ReturnMessage
			set @I_ExceptionFieldName='MainSave'
			return -1		
		end
		end

	if @MainSave<>''
		begin
		EXEC	@return_value = [dbo].[MetadataSaveRuleCheckDataSource]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@CheckType = 4 ,
				@MetaDataName = @MetadataName ,
				@SaveDataName = @MainSave
		if @return_value=-1
		begin
			EXEC	[dbo].[SysGetUIText]
					@Module = N'MetaField out of MainSave Parameter',
					@LanguageId = @I_LanguageId,
					@Text = @S_ReturnMessage OUTPUT
			set @I_ReturnMessage='ServerMessage:' + @S_ReturnMessage + @I_ReturnMessage
			set @I_ExceptionFieldName='MainSave'
			return -1		
		end
		end

	if @MainDelete<>''
		begin
		EXEC	@return_value = [dbo].[MetadataSaveRuleCheckDataSource]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@CheckType = 3,
				@DeleteDataName = @MainDelete
		if @return_value=-1
		begin
			EXEC	[dbo].[SysGetUIText]
					@Module = N'MainDelete Parameter incorrect',
					@LanguageId = @I_LanguageId,
					@Text = @S_ReturnMessage OUTPUT
			set @I_ReturnMessage='ServerMessage:' + @S_ReturnMessage + @I_ReturnMessage
			set @I_ExceptionFieldName='MainDelete'
			return -1		
		end
		end

	 --规则检查段结束



	--判断是否是新增的记录
	if not exists(select MetadataId from SysMetadata where MetadataId=@I_PKId)
	begin		
		--新增
		--执行主表的Insert
		Insert into SysMetadata (
				MetadataId,
				MetadataName,
				MetadataDescription,
				MetadataMajorVersion,
				MetadataMinorVersion,
				IsActivity,
				IsFullReadOnly,
				IsTreeViewStyle,
				IsMergeSameCell,	
				TreeViewMargedField,			
				ObjectId,
				IsMultiPageSupport,
				TreeView,
				SubTreeView,
				TreeViewColorControl,
				MainSave,
				MainView,
				MainDelete,
				IsEnterKeySupport,
				IsShowModifyHistory,
				ParentMetadataId,
				TreeWidth,
				TreeColumnCount,
				FilterField,
				Sequence,
				IsRunObjectScript,
				ScriptImportDll
				) 
				values(
				@I_PKId,
				@MetadataName,
				@Text1,
				@MetadataMajorVersion,
				@MetadataMinorVersion,
				@IsActivity,
				@IsFullReadOnly,
				@IsTreeViewStyle,	
				@IsMergeSameCell,
				@TreeViewMargedField,			
				@ObjectId,
				@IsMultiPageSupport,
				@TreeView,
				@SubTreeView,
				@TreeViewColorControl,
				@MainSave,
				@MainView,
				@MainDelete,
				@IsEnterKeySupport,
				@IsShowModifyHistory,
				@ParentMetadataId,
				@TreeWidth,
				@TreeColumnCount,
				@FilterField,
				@Sequence,
				@IsRunObjectScript,
				@ScriptImportDll
				)
		set @I_IsNewRow=1		
		set @ModifyType='Insert'
--------------copy--------------
			if @I_SourcePKId<>''
			begin
			EXEC	@return_value = [dbo].[MetadataCopyData]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@I_PKId = @I_PKId,
				@I_SourcePKId = @I_SourcePKId

				set @ModifyType='Copy'
			end
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin

		--检查记录是否受到保护
		declare @Protected bit	
		select @Protected=Protected from SysMetadata where MetadataId = @I_PKId 
		if @Protected=1
		begin
			set @I_ReturnMessage='Data has been protected'			
			return -1
		end

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		--更新
		begin tran
			update SysMetadata set
					MetadataName=@MetadataName,
					MetadataDescription=@Text1,
					MetadataMajorVersion=@MetadataMajorVersion,
					MetadataMinorVersion=MetadataMinorVersion+1,
					IsActivity=@IsActivity,
					IsFullReadOnly=@IsFullReadOnly,
					IsTreeViewStyle=@IsTreeViewStyle,
					IsMergeSameCell=@IsMergeSameCell,	
					TreeViewMargedField=@TreeViewMargedField,			
					ObjectId=@ObjectId,
					IsMultiPageSupport=@IsMultiPageSupport,
					TreeView=@TreeView,
					SubTreeView=@SubTreeView,
					TreeViewColorControl=@TreeViewColorControl,
					MainSave=@MainSave,
					MainView=@MainView,
					MainDelete=@MainDelete,
					IsEnterKeySupport=@IsEnterKeySupport,
					IsShowModifyHistory=@IsShowModifyHistory,
					ParentMetadataId=@ParentMetadataId,
					TreeWidth=@TreeWidth,
					TreeColumnCount=@TreeColumnCount,
					FilterField=@FilterField,
					Sequence=@Sequence,
					IsRunObjectScript=@IsRunObjectScript,
					ScriptImportDll=@ScriptImportDll
				where MetadataId = @I_PKId 
		 commit tran 

		 set @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT


	end

       --将Text1-Text8插入到SysText表中
		 EXEC	[dbo].[SysTextSaveModuleValue]
				@TextModule = @MetadataName,
				@Text1 = @Text1,
				@Text2 = @Text2,
				@Text3 = @Text3,
				@Text4 = @Text4,
				@Text5 = @Text5,
				@Text6 = @Text6,
				@Text7 = @Text7,
				@Text8 = @Text8

		--最后将所做的修改写入修改历史中
		if @FieldsChanged<>''	
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged


	return 0

END


