
-- =============================================
-- Author:		<administrator>
-- Create date: <07  1 2009  9:48PM>
-- Description:	为MESTxnObjectParameter创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectParameterSaveData]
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
@TxnParameterName	nvarchar(100)='',
@DataType	char(1)='',
@ParameterSequence	char(2)='',
@IsValueListUsage	bit=0,
@IsPicture bit=0,
@IsGrid	bit=0,
@ControlLine	int=0,
@ValueList	nvarchar(100)='',
@IsReadOnly	bit=0,
@IsHidden	bit=0,
@HiddenCondition nvarchar(100)='',
@IsShowTime	bit=0,
@IsSaveValueToLocal	bit=0,
@IsMustInput	bit=0,
@IsMustBeUpper	bit=0,
@IsValidation	bit=0,
@IsSplitLine	bit=0,
@MustValueMoreThan	float=0,
@MustValueLessThan	float=0,
@MustLengthMoreThan	int=0,
@MustLengthLessThan	int=0,
@MustIncludedChar	nvarchar(50)='',
@LinkToValueListParameter 	nvarchar(100)='',
@RegularExpression nvarchar(max)='',
@IsOpenFile bit=0,
@AccessCode	nvarchar(20)='',
@DefaultValue nvarchar(50)='',
@DefaultChart nvarchar(10)='',
@Text1 nvarchar(100)='',
@Text2 nvarchar(100)='',
@Text3 nvarchar(100)='',
@Text4 nvarchar(100)='',
@Text5 nvarchar(100)='',
@Text6 nvarchar(100)='',
@Text7 nvarchar(100)='',
@Text8 nvarchar(100)=''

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
	set @ModifyObject='MESTxnObjectParameter'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select MESTxnObjectParameterId from MESTxnObjectParameter 
		where TxnParameterName=@TxnParameterName and MESTxnObjectParameterId != @I_PKId
		and MESTxnObjectId=@I_ParentPKId)
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='TxnParameterName'
			return -1
		end

	--判断是否是新增的记录
	if not exists(select MESTxnObjectParameterId  from MESTxnObjectParameter 
		 where MESTxnObjectParameterId = @I_PKId)
	begin		
		
		--没有在父对象下新增也退出
		if ltrim(@I_ParentPKId)=''
		begin
			set @I_ReturnMessage='Need parent PKId'
			return -1
		end

		--新增
		--执行主表的Insert
		Insert into MESTxnObjectParameter (
				MESTxnObjectParameterId,
				MESTxnObjectId,
				TxnParameterName,
				DataType,
				ParameterSequence,
				IsValueListUsage,
				IsPicture,
				IsGrid,
				ControlLine,
				ValueList,
				IsReadOnly,
				IsHidden,
				HiddenCondition,
				IsShowTime,
				IsSaveValueToLocal,
				IsMustInput,
				IsMustBeUpper,
				IsValidation,
				MustValueMoreThan,
				MustValueLessThan,
				MustLengthMoreThan,
				MustLengthLessThan,
				MustIncludedChar,
				AccessCode,
				DefaultValue,
				DefaultChart,
				LinkToValueListParameter,
				RegularExpression,
				IsOpenFile ,
				IsSplitLine
				) 
				values(
				@I_PKId,
				@I_ParentPKId,
				@TxnParameterName,
				@DataType,
				@ParameterSequence,
				@IsValueListUsage,
				@IsPicture,
				@IsGrid,
				@ControlLine,
				@ValueList,
				@IsReadOnly,
				@IsHidden,
				@HiddenCondition,
				@IsShowTime,
				@IsSaveValueToLocal,
				@IsMustInput,
				@IsMustBeUpper,
				@IsValidation,
				@MustValueMoreThan,
				@MustValueLessThan,
				@MustLengthMoreThan,
				@MustLengthLessThan,
				@MustIncludedChar,
				@AccessCode,
				@DefaultValue,
				@DefaultChart,
				@LinkToValueListParameter,
				@RegularExpression,
				@IsOpenFile ,
				@IsSplitLine
				)
		set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

	
		--更新
		begin tran
			update MESTxnObjectParameter set
				TxnParameterName=@TxnParameterName,
				DataType=@DataType,
				ParameterSequence=@ParameterSequence,
				IsValueListUsage=@IsValueListUsage,
				IsPicture=@IsPicture ,
				IsGrid=@IsGrid,
				ControlLine=@ControlLine,
				ValueList=@ValueList,
				IsReadOnly=@IsReadOnly,
				IsHidden=@IsHidden,
				HiddenCondition=@HiddenCondition,
				IsShowTime=@IsShowTime,
				IsSaveValueToLocal=@IsSaveValueToLocal,
				IsMustInput=@IsMustInput,
				IsMustBeUpper=@IsMustBeUpper,
				IsValidation=@IsValidation,
				MustValueMoreThan=@MustValueMoreThan,
				MustValueLessThan=@MustValueLessThan,
				MustLengthMoreThan=@MustLengthMoreThan,
				MustLengthLessThan=@MustLengthLessThan,
				MustIncludedChar=@MustIncludedChar,
				AccessCode=@AccessCode,
				DefaultValue=@DefaultValue,
				DefaultChart=@DefaultChart,
				LinkToValueListParameter=@LinkToValueListParameter,
				RegularExpression=@RegularExpression,
				IsOpenFile =@IsOpenFile ,
				IsSplitLine=@IsSplitLine
				where
				MESTxnObjectParameterId = @I_PKId 
		 commit tran 

		 set @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

       --将Text1-Text8插入到SysText表中
		 EXEC	[dbo].[SysTextSaveModuleValue]
				@TextModule = @TxnParameterName,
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

