
-- =============================================
-- Author:		<OrBit Team >
-- Create date: <2008.8.8>
-- Description:	删除插件表的数据
-- =============================================
CREATE PROCEDURE [dbo].[SysPluginDeleteData]
@I_ReturnMessage nvarchar(max)='' output,--返回的信息,支持多语言
@I_LanguageId char(1)='1',			--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个Delete过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	if ltrim(@I_PKid)='' 
		return 0

	IF ISNULL(@I_OrBitUserId,'') NOT IN ('SUR100000001','SUR1000004LL','SUR10000018D')
	BEGIN
		set @I_ReturnMessage='ServerMessage:非超级管理员不允许执行删除'
		return -1
	END

	--SELECT * FROM dbo.SysUser WHERE UserName ='YF1002'

	--检查记录是否受到保护
	declare @Protected BIT=0

	select @Protected=Protected from SysPlugIn where PlugInId = @I_PKId

	if @Protected=1
	begin
		set @I_ReturnMessage='Data has been protected'
		return -1
	end

	--获取删除前的记录
  	declare @FieldsChanged nvarchar(max)=''
	EXEC SysGetTableFieldsCombine 'SysPlugIn',@I_PKId,@FieldsChanged output

	--执行Delete
	begin tran
		delete SysPlugIn where PlugInId = @I_PKId
	Commit Tran

	--将所做的删除写入修改历史中
	EXEC [dbo].[SysWriteInModifyHistory]
			@ObjectName = 'SysPlugIn',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged
END