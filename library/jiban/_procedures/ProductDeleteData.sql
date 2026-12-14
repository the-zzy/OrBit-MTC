



-- =============================================
-- Author:		<OrBit Team H.R.>
-- Create date: <2008.8.8>
-- Description:	删除Product表的数据
-- =============================================
CREATE PROCEDURE [dbo].[ProductDeleteData] 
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

	set @I_ReturnMessage='ServerMessage:不允许删除!'
	return -1

   	if ltrim(@I_PKid)='' 
	return 0
	declare @IsDefaultProduct bit
	declare @ProductRootId char(12)

DECLARE @XiaoMiTagId NVARCHAR(50)
DECLARE @EMCC NVARCHAR(50)
DECLARE @Device_Id NVARCHAR(50)
DECLARE @CustomerType NVARCHAR(50)
DECLARE @Brand NVARCHAR(50)
DECLARE @htcpone NVARCHAR(50)
DECLARE @htcptwo NVARCHAR(50)
DECLARE @DDR NVARCHAR(50)

	select @ProductRootId=ProductRootId from product where productid=@I_PKid
	begin tran
		delete ProductReplace where productid=@I_PKid
	Commit Tran

    --判断如果删除的产品在根下仅有一个，那么连根也删除
	declare @prodCount float
	select @prodCount=count(productid) from product where ProductRootId=@ProductRootId
	if @prodCount=1
		set @I_ParentPKId='delete root'

    --删除根及下层
	if @I_ParentPKId<>''
	begin

		--获取删除前的记录	
  		declare @FieldsChanged nvarchar(max)
		EXEC	SysGetTableFieldsCombine 'product',@I_PKId,@FieldsChanged output


		--执行Delete
		begin tran
			delete product where ProductRootId=@ProductRootId
		Commit Tran
		begin tran
			delete productRoot where ProductRootId=@ProductRootId
		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'product',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0
	end

	--删除非默认产品
	select @IsDefaultProduct=IsDefaultProduct from product where productid=@I_PKid
	if @IsDefaultProduct=0
	begin
		--执行Delete
		begin tran
			delete product where productid=@I_PKid
		Commit Tran
		return 0
	end

	--如删除的是默认产品,则需要再指定一个默认产品.
	if @IsDefaultProduct=1
	begin
		declare @ProductId char(12)
		select @ProductId=ProductId from product where ProductRootId = @ProductRootId 
				and IsDefaultProduct=0
		--重设默认产品
		begin tran
			update product set IsDefaultProduct=1 where productid=@ProductId
		Commit Tran
		begin tran
			update productRoot set DefaultProductId=@ProductId,
			--
			XiaoMiTagId	=@XiaoMiTagId ,
			EMCC =@EMCC ,
			Device_Id	=@Device_Id ,
			htcpone =@htcpone,
			htcptwo=@htcptwo,
			DDR=@DDR
			--
			 where ProductRootId = @ProductRootId
		Commit Tran
		--执行Delete
		begin tran
			delete product where productid=@I_PKid
		Commit Tran
		--将新的默认产品返回客户端
		set @I_ReturnMessage=@ProductId	

		return 0
	end
  
END





