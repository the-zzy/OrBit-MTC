-- =============================================
-- Author:		<administrator>
-- Create date: <06 29 2009  5:31PM>
-- Description:	为MESTxnObject创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectSaveData]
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
@MESTxnObjectName	nvarchar(50)='',
@MESTxnObjectDesc	nvarchar(100)='',
@IsActivity	bit=1,
@MESTxnObjectType	char(2)='',
@MESTxnObjectTypeDesc	nvarchar(100)='',
@ColumnCount	int=0,
@FieldWidth	int=0,
@FieldSpace	int=0,
@CreateDate	datetime=null,
@IsThirdDllUsage 	bit=1,
@ThirdDllFileName 	nvarchar(100)='',
@IsDefaultMESTxn	bit=1,
@IsStaticRun	bit=1,
@AccessCode nvarchar(20)='',
@IsUserUI 	bit=0,
@IsRunObjectScript	bit=0,
@BackgroundPicture 	nvarchar(50)='',
@AutoRefreshSec 	int=0,
@ScriptImportDll nvarchar(500)='',
@DTxnSubmitParameter nvarchar(1000)='',
@DTxnSubmitTxn nvarchar(500)='',
@MessageBoxLine int=0,
@Text1 nvarchar(100)='',
@Text2 nvarchar(100)='',
@Text3 nvarchar(100)='',
@Text4 nvarchar(100)='',
@Text5 nvarchar(100)='',
@Text6 nvarchar(100)='',
@Text7 nvarchar(100)='',
@Text8 nvarchar(100)=''

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！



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
	set @ModifyObject='MESTxnObject'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	--if (@MESTxnObjectType='30')
	--	and (@IsThirdDllUsage=0 or ltrim(@ThirdDllFileName)='')
	--begin
	--		set @I_ReturnMessage='Need ThirdDllFileName'
	--		set @I_ExceptionFieldName='ThirdDllFileName'
	--		return -1
	--end

	if exists(select MESTxnObjectId from MESTxnObject 
		where MESTxnObjectName=@MESTxnObjectName and MESTxnObjectId  != @I_PKId)		
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='MESTxnObjectName'
			return -1
		end
	--判断是否是新增的记录
	if not exists(select MESTxnObjectId from MESTxnObject 
		 where MESTxnObjectId = @I_PKId)
	begin	

		--新增
		--执行主表的Insert
		Insert into MESTxnObject(
					MESTxnObjectId,
					MESTxnObjectName,
					MESTxnObjectDesc,
					IsActivity,
					MESTxnObjectType,
					ColumnCount,
					FieldWidth,
					FieldSpace,
					IsThirdDllUsage,
					ThirdDllFileName,
					DTxnSubmitParameter,
					DTxnSubmitTxn,
					IsDefaultMESTxn,
					IsStaticRun,
					AccessCode,
					IsUserUI,
					IsRunObjectScript,
					BackgroundPicture,
					AutoRefreshSec,
					ScriptImportDll,
					MessageBoxLine
				) 
				values(
					@I_PKId ,
					@MESTxnObjectName,
					@MESTxnObjectDesc,
					@IsActivity,
					@MESTxnObjectType,
					@ColumnCount,
					@FieldWidth,
					@FieldSpace,
					@IsThirdDllUsage,
					@ThirdDllFileName,
					@DTxnSubmitParameter,
					@DTxnSubmitTxn,
					@IsDefaultMESTxn,
					@IsStaticRun,
					@AccessCode,
					@IsUserUI,
					@IsRunObjectScript,
					@BackgroundPicture,
					@AutoRefreshSec,
					@ScriptImportDll,
					@MessageBoxLine
				)
		set @I_IsNewRow=1		
		set @ModifyType='Insert'
			--判断是否拷贝
           if @I_SourcePKId<>''
			begin
			EXEC	@return_value = [dbo].[MESTxnObjectCopyData]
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

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		--更新
		begin tran
			update MESTxnObject set
					MESTxnObjectId=@I_PKId ,
					MESTxnObjectName=@MESTxnObjectName,
					MESTxnObjectDesc=@MESTxnObjectDesc,
					IsActivity=@IsActivity,
					MESTxnObjectType=@MESTxnObjectType,
					ColumnCount=@ColumnCount,
					FieldWidth=@FieldWidth,
					FieldSpace=@FieldSpace,
				    IsThirdDllUsage=@IsThirdDllUsage,
					ThirdDllFileName=@ThirdDllFileName,
					DTxnSubmitParameter=@DTxnSubmitParameter,
					DTxnSubmitTxn=@DTxnSubmitTxn,
					IsDefaultMESTxn=@IsDefaultMESTxn,
					IsStaticRun=@IsStaticRun,
					AccessCode=@AccessCode,
					IsUserUI=@IsUserUI,
					IsRunObjectScript=@IsRunObjectScript,
					BackgroundPicture=@BackgroundPicture,
					AutoRefreshSec=@AutoRefreshSec,
					ScriptImportDll=@ScriptImportDll,
					MessageBoxLine=@MessageBoxLine
				where
				MESTxnObjectId= @I_PKId 
		 commit tran 

		 set @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

  --将Text1-Text8插入到SysText表中
		 EXEC	[dbo].[SysTextSaveModuleValue]
				@TextModule = @MESTxnObjectName,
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


