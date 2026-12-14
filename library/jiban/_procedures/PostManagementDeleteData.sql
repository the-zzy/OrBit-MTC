

-- =============================================
-- Author:		<OrBit Team >
-- Create date: <2012.06.25>
-- Description:	删除SysUser表的数据
-- =============================================
CREATE PROCEDURE [dbo].[PostManagementDeleteData] 
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个Delete过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	declare @UserName nvarchar(20)
	declare @UserDescription nvarchar(200)
	declare @SiteId char(12)
	declare @historyuserListId char(12)
		
	Select @UserName=UserName,@UserDescription=UserDescription,@SiteId=SiteId From SysUser
	Where UserId=@I_PKId
	
  	if ltrim(@I_PKid)='' 
	return 0
	
	--检查记录是否受到保护
	declare @Protected bit	
	select @Protected=Protected from SysUser where UserId = @I_PKId 
	if @Protected=1
	begin
		set @I_ReturnMessage='Data has been protected'			
		return -1
	end
	IF Right(@UserName,2)='BZ'
	Begin
		set @I_ReturnMessage='ServerMessage:此用户为固定用户，不能删除'			
		return -1
	End
	
	
	

	IF not exists(Select historyuserListId From historyuserList Where UserName=@UserName)
	Begin
		exec SysGetObjectPKid '','historyuserList',@historyuserListId output
		Insert into historyuserList(historyuserListId,UserId,UserName,UserDescription,SiteId)
		Values( @historyuserListId,@I_PKId,@UserName,@UserDescription,@SiteId)
	
	End
	--获取删除前的记录	
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'SysUser',@I_PKId,@FieldsChanged output
	--执行Delete
	begin tran
		delete SysUser where UserId = @I_PKId 
	Commit Tran

	--将所做的删除写入修改历史中
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = 'SysUser',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

END


