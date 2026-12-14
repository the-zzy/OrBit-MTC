





-- =============================================
-- Author:		<OrBit Team >
-- Create date: <2008.8.8>
-- Description:	保存岗位管理数据，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[PostManagementSaveData] 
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

@UserName	nvarchar(100)='',
@UserDescription	nvarchar(200)='',
@UserSex	char(1)='',
@UserPassword	nvarchar(100)='',
@UserPasswordVerify	nvarchar(100)='',
@DivisionId char(12) = '',
@DivisionName	nvarchar(100)='',
@IsActivity	bit=0,
@MailAddress	nvarchar(100)=0,
@IsPasswordLongLive bit=0,
@IsChangePasswordWhenLogin bit=0,
@ChangePasswordDate datetime=null,
@Phone	nvarchar(100)=0,
@FactoryId char(12) = '',
@FactoryName nvarchar(50) = '',
@SiteId char(12) = '',
@SiteName nvarchar(50) = '',
@ProductId char(12) = '',
@ProductName nvarchar(50) = '',
@CheckStartDate datetime=null,
@CheckEndDate datetime=null,
@NoCheckEndDate bit=0,
@ShiftId char(12) = '',
@ShiftName nvarchar(50) = ''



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
	declare @Password varbinary(max)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
	declare @UserGroupId char(12)
    declare @SysUser_UserGroupId char(12)
	

	Select @SiteId=SiteId From SysUser Where UserId=@I_OrBitUserId

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='SysUser'
	set @ModifyType =''

	set @Password=dbo.fn_EncryptString(@UserPassword)


	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

--	set @I_ReturnMessage='Debug:' + @I_ParentPKId
--	return -1

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select UserId from SysUser 
		where UserName=@UserName and UserId  != @I_PKId)
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='UserName'
			return -1
		end

	if @UserPassword<>@UserPasswordVerify
		begin
			set @I_ReturnMessage='Password verify error'
			set @I_ExceptionFieldName='UserPasswordVerify'
			return -1
		end

	--判断是否是新增的记录
	if not exists(select UserId from SysUser 
		 where UserId  = @I_PKId)
	begin		


		--新增
		--执行主表的Insert
		Insert into SysUser (
				UserId,
				UserName,
				UserDescription,
				UserSex,
				UserPassword,
				DivisionId,
				IsActivity,
				IsPasswordLongLive,
				IsChangePasswordWhenLogin,
				ChangePasswordDate,
				MailAddress,
				Phone,
				FactoryId,
				SiteId,
                ProductId,
                CheckStartDate,
                CheckEndDate,
                NoCheckEndDate,
                ShiftId
				) 
				values(
				@I_PKId,
				@UserName,
				@UserDescription,
				@UserSex,
				@Password,
				@DivisionId,
				@IsActivity,
				@IsPasswordLongLive,
				@IsChangePasswordWhenLogin,
				GETDATE(),
				@MailAddress,
				@Phone,
				@FactoryId,
				@SiteId,
                @ProductId,
                @CheckStartDate,
                @CheckEndDate,
                @NoCheckEndDate,
                @ShiftId
				)
				IF Right(@I_OrBitUserName,5)='OQCBZ'
				Begin
				   exec SysGetObjectPKid '','SysUser_UserGroup',@SysUser_UserGroupId output
				   Set @UserGroupId='SUG1000000TP'
				   Insert into SysUser_UserGroup(User_UserGroupId,UserId,UserGroupId)
				   Values (@SysUser_UserGroupId,@I_PKId,@UserGroupId)
				End
				IF Right(@I_OrBitUserName,4)='FGBZ'
				Begin
				   exec SysGetObjectPKid '','SysUser_UserGroup',@SysUser_UserGroupId output
				   Set @UserGroupId='SUG1000000TT'
				   Insert into SysUser_UserGroup(User_UserGroupId,UserId,UserGroupId)
				   Values (@SysUser_UserGroupId,@I_PKId,@UserGroupId)
				End		
				IF Right(@I_OrBitUserName,4)='LABZ'
				Begin
				   exec SysGetObjectPKid '','SysUser_UserGroup',@SysUser_UserGroupId output
				   Set @UserGroupId='SUG1000000U6'
				   Insert into SysUser_UserGroup(User_UserGroupId,UserId,UserGroupId)
				   Values (@SysUser_UserGroupId,@I_PKId,@UserGroupId)
				End	
		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
	--检查记录是否受到保护
		declare @Protected bit	
		select @Protected=Protected from SysUser 
			where UserId = @I_PKId 
		if @Protected=1
		begin
			set @I_ReturnMessage='Data has been protected'			
			return -1
		end

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output


		--更新

		
			if Exists(Select 1 From SysUser Where UserId=@I_PKId and UserName like '%BZ')
			begin
				update  SysUser set
					UserDescription=@UserDescription,
					UserSex=@UserSex,
					UserPassword=@Password,
					Divisionid=@Divisionid,
					IsActivity=@IsActivity,
					IsPasswordLongLive=@IsPasswordLongLive,
					IsChangePasswordWhenLogin=@IsChangePasswordWhenLogin,
					ChangePasswordDate=GETDATE(),
					MailAddress=@MailAddress,
					Phone=@Phone,
					ProductId=@ProductId,
					CheckStartDate=@CheckStartDate,
					CheckEndDate=@CheckEndDate,
					NoCheckEndDate=@NoCheckEndDate,
					ShiftId=@ShiftId
					where
					UserId = @I_PKId 
			end
			Else
			Begin
				update  SysUser set
					UserName=@UserName,
					UserDescription=@UserDescription,
					UserSex=@UserSex,
					UserPassword=@Password,
					Divisionid=@Divisionid,
					IsActivity=@IsActivity,
					IsPasswordLongLive=@IsPasswordLongLive,
					IsChangePasswordWhenLogin=@IsChangePasswordWhenLogin,
					ChangePasswordDate=GETDATE(),
					MailAddress=@MailAddress,
					Phone=@Phone,
					ProductId=@ProductId,
					CheckStartDate=@CheckStartDate,
					CheckEndDate=@CheckEndDate,
					NoCheckEndDate=@NoCheckEndDate,
					ShiftId=@ShiftId
					where
					UserId = @I_PKId 
			End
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



	return 0
END






