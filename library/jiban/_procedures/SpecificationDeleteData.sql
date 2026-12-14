




-- =============================================
-- Author:		<OrBit Team H.R.>
-- Create date: <2008.8.8>
-- Description:	删除Specification表的数据
-- =============================================
CREATE PROCEDURE [dbo].[SpecificationDeleteData] 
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
	set @I_ReturnMessage='ServerMessage:不允许删除'
	return -1
   	if ltrim(@I_PKid)='' 
	return 0
	declare @IsDefaultSpecification bit
	declare @SpecificationRootId char(12)

	select @SpecificationRootId=SpecificationRootId from Specification where Specificationid=@I_PKid

	begin tran
		delete Specification_Resource where Specificationid=@I_PKid
	

		delete  Specification_User where Specificationid=@I_PKid
	
		---==========删除多级  Author:terry=============----------
		EXEC	 [dbo].[SpecificationMultilevelDeleteData]
		@I_ReturnMessage = @I_ReturnMessage OUTPUT,
		@I_ParentPKId = @I_PKid

		delete Specification_MESTxnObject where Specificationid=@I_PKid

         
	Commit Tran

    --判断如果删除的产品在根下仅有一个，那么连根也删除
	declare @prodCount float
	select @prodCount=count(Specificationid) from Specification where SpecificationRootId=@SpecificationRootId
	if @prodCount=1
		set @I_ParentPKId='delete root'

	--获取删除前的记录	
	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'Specification',@I_PKId,@FieldsChanged output


    --删除根及下层
	if @I_ParentPKId<>''
	begin


		--执行Delete
		begin tran
			delete Specification where SpecificationRootId=@SpecificationRootId
		Commit Tran
		begin tran
			delete SpecificationRoot where SpecificationRootId=@SpecificationRootId
		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'Specification',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end

	--删除非默认产品
	select @IsDefaultSpecification=IsDefaultSpecification from Specification where Specificationid=@I_PKid
	if @IsDefaultSpecification=0
	begin
		--执行Delete
		begin tran
			delete Specification where Specificationid=@I_PKid
		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'Specification',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged
		return 0
	end

	--如删除的是默认产品,则需要再指定一个默认产品.
	if @IsDefaultSpecification=1
	begin
		declare @SpecificationId char(12)
		select @SpecificationId=SpecificationId from Specification where SpecificationRootId = @SpecificationRootId 
				and IsDefaultSpecification=0
		--重设默认产品
		begin tran
			update Specification set IsDefaultSpecification=1 where Specificationid=@SpecificationId
		Commit Tran
		begin tran
			update SpecificationRoot set DefaultSpecificationId=@SpecificationId where SpecificationRootId = @SpecificationRootId
		Commit Tran
		--执行Delete
		begin tran
			delete Specification where Specificationid=@I_PKid
		Commit Tran
		--将新的默认产品返回客户端
		set @I_ReturnMessage=@SpecificationId	

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'Specification',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end
  
END





