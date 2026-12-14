-- =============================================
-- Author:		<henry>
-- Create date: <09  2 2010  2:01PM>
-- Description:	为Label创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelSaveData]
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
@LabelName  nvarchar(100)='',
@LabelRevision  nvarchar(20)='',
@LabelDescription  nvarchar(200)='',
@IsActivity bit=0,
@LabelFile  nvarchar(100)='',
@DrawingSheet  nvarchar(100)='',
@CustomerId  char(12)='',
@CustomerName nvarchar(100)='',
@ModifyDate datetime='',
@CreateDate datetime='',
@CreateUserId char(12)='',
@O_SQL_LabelSQLString nvarchar(max)='',
@OrderFieldSettingId char(12)='',
@OrderName  nvarchar(500)='',
@LabelDataSource NVARCHAR(500)=''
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
	declare @LabelUserId char(12)
	declare @OrderFieldSettingItemId char(12)
	declare @FieldName nvarchar(500)
	declare @FieldDesc nvarchar(500)
	declare @LabelItemId char(12)
	declare @i int
	DECLARE @LabelType VARCHAR(20);

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='Label'   --这里必须要是当前操作的表名
	set @ModifyType =''
	set @LabelUserId=''
	set @OrderFieldSettingItemId=''
	set @FieldName=''
	set @FieldDesc=''
	set @LabelItemId=''
	set @i=1

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

    if CHARINDEX('\', @LabelFile)>0
	begin
		set @LabelFile=REVERSE(SUBSTRING(REVERSE(@LabelFile),1,CHARINDEX('\',REVERSE(@LabelFile))-1))
	end

	if CHARINDEX('\', @DrawingSheet)>0
	begin
		set @DrawingSheet=REVERSE(SUBSTRING(REVERSE(@DrawingSheet),1,CHARINDEX('\',REVERSE(@DrawingSheet))-1))
	end

	select @LabelName=FtpFileName from FtpFile where FtpFileId=@LabelFile

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select LabelId from Label where LabelName=@LabelName and LabelId  != @I_PKId )		
	begin
		set @I_ReturnMessage='NamingConflicts'
		set @I_ExceptionFieldName='LabelName'
		return -1
	END
	
	IF @I_PlugInCommand = 'LABSK'
		SET @LabelType = 'SKD'

    if not exists(SELECT LabelId FROM Label WHERE LabelId=@I_PKId)
	begin
		Insert into Label(
		     LabelId,
		     LabelName,
		     LabelRevision,
		     LabelDescription,
		     LabelFile,
		     LabelType,
			 DrawingSheet,
		     LabelSQLString,
		     CustomerId,
			 OrderFieldSettingId,
			 ModifyUserId,
		     CreateUserId,
		     LabelDataSource,
		     IsActivity
		 )Values(
             @I_PKId,
             @LabelName,
             @LabelRevision,
             @LabelDescription,
             @LabelFile,
             @LabelType,
			 @DrawingSheet,
             @O_SQL_LabelSQLString,
             @CustomerId,
			 @OrderFieldSettingId,
			 @I_OrBitUserId,
             @I_OrBitUserId,
             @LabelDataSource,
             1
         )

		declare mycursor cursor for 
		select OrderFieldSettingItemId from OrderFieldSettingItem where OrderFieldSettingId=@OrderFieldSettingId  order by OrderFieldSettingItemId  	 
		open mycursor 
		fetch next from mycursor into @OrderFieldSettingItemId
		while @@FETCH_STATUS = 0 
		begin
		    select  @FieldName=FieldName,@FieldDesc=FieldDesc 
			from FieldSetting
            inner join OrderFieldSettingItem on OrderFieldSettingItem.FieldSettingId=FieldSetting.FieldSettingId 
			where OrderFieldSettingItemId=@OrderFieldSettingItemId
           
		    --申请主键
			EXEC SysGetObjectPKid '','LabelItem',@LabelItemId OUTPUT
             
			insert into LabelItem (
			        LabelItemId,
					LabelId,
					Sequence,
					IsActivity,
					ParameterName,
					ParameterDesc)
				values(
					@LabelItemId,
					@I_PKId,
					@i,
					1,
					@FieldName,
					@FieldDesc)

            set @i=@i+1
			fetch next from mycursor into @OrderFieldSettingItemId
		end
		close mycursor 
		deallocate mycursor 
			
		--select * from LabelUser
		--申请主键
  --      EXEC SysGetObjectPKid '','LabelUser',@LabelUserId OUTPUT 
		--Insert into LabelUser(
		--        LabelUserId,
		--	    LabelId,
		--		UserId)
		--	values(
		--		@LabelUserId,
		--		@I_PKId,
		--		@I_OrBitUserId
		--		)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
	end
    else
	begin
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		Update Label set 
			LabelName=@LabelName,
			LabelRevision=@LabelRevision,
			LabelDescription=@LabelDescription,
			LabelFile=@LabelFile,
			LabelType = @LabelType,
			DrawingSheet=@DrawingSheet,
			LabelSQLString=@O_SQL_LabelSQLString,			
			CustomerId=@CustomerId,
			OrderFieldSettingId=@OrderFieldSettingId,
			ModifyUserId=@I_OrBitUserId,
			LabelDataSource=@LabelDataSource,
			ModifyDate=GETDATE()
		WHERE LabelId=@I_PKId
	     
	    --更新模板参数
		delete from LabelItem where LabelId=@I_PKId

		declare mycursor cursor for 
		select OrderFieldSettingItemId from OrderFieldSettingItem where OrderFieldSettingId=@OrderFieldSettingId  order by OrderFieldSettingItemId  	 
		open mycursor 
		fetch next from mycursor into @OrderFieldSettingItemId
		while @@FETCH_STATUS = 0 
		begin
		    select  @FieldName=FieldName,@FieldDesc=FieldDesc from FieldSetting
                        inner join OrderFieldSettingItem on OrderFieldSettingItem.FieldSettingId=FieldSetting.FieldSettingId 
						where OrderFieldSettingItemId=@OrderFieldSettingItemId
            --申请主键
            EXEC SysGetObjectPKid '','LabelItem',@LabelItemId OUTPUT
             
			insert into LabelItem (
			        LabelItemId,
					LabelId,
					Sequence,
					IsActivity,
					ParameterName,
					ParameterDesc)
				values(
					@LabelItemId,
					@I_PKId,
					@i,
					1,
					@FieldName,
					@FieldDesc
					)

            set @i=@i+1
			fetch next from mycursor into @OrderFieldSettingItemId
		end
		close mycursor 
		deallocate mycursor 
				     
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
END