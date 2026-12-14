














-- =============================================
-- Author:		<OrBit Team H.R.>
-- Create date: <2008.8.8>
-- Description:	保存SysMetadataQuery的数据，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[MetadataQuerySaveData] 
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
@FieldName	nvarchar(100)='',
@DataType char(1)='',
@FieldSequence nvarchar(5)='',
@IsValueListUsage	bit='',
@ControlLine	int=0,
@ValueList	nvarchar(100)='',
@IsReadOnly	bit=0,
@IsValidation	bit=0,
@IsHidden	bit=0,
@IsShowTime	bit=0,
@LinkToValueListField	nvarchar(100)='',
@IsOpenFile bit=0,
@Text1 nvarchar(100)='',
@Text2 nvarchar(100)='',
@Text3 nvarchar(100)='',
@Text4 nvarchar(100)='',
@Text5 nvarchar(100)='',
@Text6 nvarchar(100)='',
@Text7 nvarchar(100)='',
@Text8 nvarchar(100)=''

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
	set @ModifyObject='SysMetadataQuery'
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end


--		Debug示例
--		set @I_ReturnMessage='Debug:' + @I_PKid +@I_ParentPKId
--		return -1

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select MetadataQueryId from SysMetadataQuery 
		where FieldName=@FieldName and MetadataQueryId != @I_PKId
		and MetadataFieldGroupId=@I_ParentPKId)
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='FieldName'
			return -1
		end

	--判断是否是新增的记录
	if not exists(select MetadataQueryId from SysMetadataQuery
		 where MetadataQueryId = @I_PKId)
	begin		
		
		--没有在父对象下新增也退出
		if ltrim(@I_ParentPKId)=''
		begin
			set @I_ReturnMessage='Need parent PKId'
			return -1
		end

		--新增
		--执行主表的Insert
		Insert into SysMetadataQuery (
				MetadataQueryId,
				MetadataFieldGroupId,
				FieldName,
				DataType,
				IsValueListUsage,
				ControlLine,
				ValueList,
				IsReadOnly,
				IsHidden,
				IsShowTime,
				FieldSequence,
				LinkToValueListField,
				IsOpenFile 
				) 
				values(
				@I_PKId,
				@I_ParentPKId,
				@FieldName,
				@DataType,
				@IsValueListUsage,
				@ControlLine,
				@ValueList,
				@IsReadOnly,
				@IsHidden,
				@IsShowTime ,
				@FieldSequence,	
				@LinkToValueListField,
				@IsOpenFile 
				)
		set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
	--检查记录是否受到保护
		declare @Protected bit	
		select @Protected=Protected from SysMetadataField 
			where MetadataFieldId = @I_PKId 
		if @Protected=1
		begin
			set @I_ReturnMessage='Data has been protected'			
			return -1
		end

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output


		--更新
		begin tran
			update SysMetadataQuery set
				FieldName=@FieldName,
				DataType=@DataType,
				IsValueListUsage=@IsValueListUsage,
				ControlLine=@ControlLine,
				ValueList=@ValueList,
				IsReadOnly=@IsReadOnly,
				IsHidden=@IsHidden,
				IsShowTime=@IsShowTime ,
				FieldSequence=@FieldSequence,
				LinkToValueListField=@LinkToValueListField,
				IsOpenFile=@IsOpenFile 
				where
				MetadataQueryId = @I_PKId 
		 commit tran 

		 set @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

       --将Text1-Text8插入到SysText表中
		 EXEC	[dbo].[SysTextSaveModuleValue]
				@TextModule = @FieldName,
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















