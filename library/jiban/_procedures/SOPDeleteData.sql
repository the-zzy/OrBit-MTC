




-- =============================================
-- Author:		<OrBit Team H.R.>
-- Create date: <2008.8.8>
-- Description:	删除SOP表的数据
-- =============================================
CREATE PROCEDURE [dbo].[SOPDeleteData] 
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
--以上变量为系统服务固定接口参数，必须在每一个Delete过程中实现.>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

   	if ltrim(@I_PKid)='' 
	return 0
	declare @IsDefaultSOP bit
	declare @SOPRootId char(12)

	select @SOPRootId=SOPRootId from SOP where SOPid=@I_PKid


    --判断如果删除的产品在根下仅有一个，那么连根也删除
	declare @prodCount float
	select @prodCount=count(SOPid) from SOP where SOPRootId=@SOPRootId
	if @prodCount=1
		set @I_ParentPKId='delete root'

	--获取删除前的记录	
	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'SOP',@I_PKId,@FieldsChanged output


    --删除根及下层
	if @I_ParentPKId<>''
	begin


		--执行Delete
		begin tran
			delete SOP where SOPRootId=@SOPRootId
		Commit Tran
		begin tran
			delete SOPRoot where SOPRootId=@SOPRootId
		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'SOP',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end

	--删除非默认产品
	select @IsDefaultSOP=IsDefaultSOP from SOP where SOPid=@I_PKid
	if @IsDefaultSOP=0
	begin
		--执行Delete
		begin tran
			delete SOP where SOPid=@I_PKid
		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'SOP',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged
		return 0
	end

	--如删除的是默认产品,则需要再指定一个默认产品.
	if @IsDefaultSOP=1
	begin
		declare @SOPId char(12)
		select @SOPId=SOPId from SOP where SOPRootId = @SOPRootId 
				and IsDefaultSOP=0
		--重设默认产品
		begin tran
			update SOP set IsDefaultSOP=1 where SOPid=@SOPId
		Commit Tran
		begin tran
			update SOPRoot set DefaultSOPId=@SOPId where SOPRootId = @SOPRootId
		Commit Tran
		--执行Delete
		begin tran
			delete SOP where SOPid=@I_PKid
		Commit Tran
		--将新的默认产品返回客户端
		set @I_ReturnMessage=@SOPId	

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'SOP',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end
  
END





