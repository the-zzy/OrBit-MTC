
-- =============================================
-- Author:		<terry>
-- Create date: <08 10 2012 10:38AM>
-- Description:	为QuestionDC创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[QuestionDCSaveData]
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
@QuestionSimple  nvarchar(50)='',
@QuestionDescription  nvarchar(4000)='',
@QuestionFileUrl nvarchar(200)='',
@QuestionSolveDescription  nvarchar(4000)='',
@QuestionSum  nvarchar(50)='',
@SiteId  char(12)='',
@CreateUserId  char(12)='',
@CreateUserName  nvarchar(50)='',
@CreateUserphone  nvarchar(200)='',
@SolveUserName  nvarchar(50)='',
@SolveUserId  char(12)='',
@QuestionStatus nvarchar(20)='',
@IsAllSee bit=0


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
	set @ModifyObject='QuestionDC'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end
	
	
	--declare @QuestionFileUrlEX nvarchar(2000)
	--declare @FileUrlOrig nvarchar(2000)
	--set @QuestionFileUrlEX = ''
	--if LTRIM(RTRIM(@QuestionFileUrl)) <> ''
	--begin
	--	select @FileUrlOrig =rtrim(replace(ParameterValueEx,'/r',''))  from SysParameter where ParameterName = '[Upload File Path]' and ParameterValue=@I_PlugInCommand
	--	select @QuestionFileUrlEX =replace(replace(@QuestionFileUrl,@FileUrlOrig,ParameterValueEx),'\','/') from SysParameter where ParameterName = '[Upload File Path Replace]' and ParameterValue=@I_PlugInCommand
	--end

	--set @QuestionStatus = substring(@QuestionStatus,1,2)
	
    if not exists(SELECT QuestionDCId FROM QuestionDC WHERE QuestionDCId=@I_PKId)
		begin
		
		set @CreateUserId = @I_OrBitUserId  
		--select @CreateUserName = @I_OrBitUserName+' '+ISNULL(UserName,'') from SysUser where UserId = @CreateUserId
		
		select @SiteId = Siteid from SysUser where UserId = @CreateUserId
		
		Insert into QuestionDC(
				 QuestionDCId,
				 QuestionSimple,
				 QuestionDescription,
				 QuestionFileUrl,
				 QuestionSum,
				 SiteId,
				 CreateUserId,
				 CreateUserName,
				 CreateUserphone 
				 
      )Values(
				 @I_PKId,
				 @QuestionSimple,
				 @QuestionDescription,
				 @QuestionFileUrl,
				 @QuestionSum,
				 @SiteId,
				 @CreateUserId,
				 @CreateUserName,
				 @CreateUserphone 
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
			--declare @QuestionStatusOld nvarchar(10)

			if exists(select 1 from SysUser_UserGroup where UserId=@I_OrBitUserId and UserGroupId = 'SUG100000001')
			begin
					Update QuestionDC set
					QuestionSimple=@QuestionSimple,
					QuestionDescription=@QuestionDescription,
					QuestionFileUrl=@QuestionFileUrl,
					QuestionSolveDescription=@QuestionSolveDescription,
					SolveUserName=@I_OrBitUserName,
					SolveUserId=@I_OrBitUserId,
					QuestionStatus = @QuestionStatus,
					IsAllSee = @IsAllSee
					WHERE QuestionDCId=@I_PKId
					
					--if @QuestionStatus <> '00'
					--begin
					--	Update QuestionDC set 
					--	SolveUserName=@I_OrBitUserName,  
					--	SolveUserId=@I_OrBitUserId
					--	WHERE QuestionDCId=@I_PKId
					--end
					
					
			end
			else
			begin
			
				if exists(select 1 from QuestionDC WHERE QuestionDCId=@I_PKId and (QuestionStatus = '20' or IsAllSee = 1))
				begin
					set @I_ReturnMessage='ServerMessage:此问题已有解决方案或已被所有可见,不允许修改!'
					return -1
				end 
				Update QuestionDC set 
				QuestionSimple=@QuestionSimple,
				QuestionDescription=@QuestionDescription,
				QuestionFileUrl=@QuestionFileUrl,
				CreateUserphone=@CreateUserphone
				WHERE QuestionDCId=@I_PKId and QuestionStatus <> '20'
				and IsAllSee = 0
			end
		 
			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		end

    	--最后将所做的修改入修改历史中
		if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0

END

