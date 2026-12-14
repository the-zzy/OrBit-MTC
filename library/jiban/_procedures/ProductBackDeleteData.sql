
-- =============================================
-- Author:		<neil>
-- Create date: <03 31 2012 11:38AM>
-- Description:	删除ProductBack表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductBackDeleteData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'ProductBack',@I_PKId,@FieldsChanged output
	
	declare @ProductBackStatus nvarchar(10)
	
	select @ProductBackStatus = ProductBack.ProductBackStatus 
	from  ProductBack 
		where ProductBack.ProductBackId = @I_PKId 
	
	if @ProductBackStatus != '10'
	begin
		set @I_ReturnMessage= 'ServerMessage:失败！退料单只有【已创建】状态才可删除!'
		return -1
	end

	begin tran
		delete ProductBackItemLot 
		from ProductBackItemLot inner join 
		ProductBackItem on ProductBackItemLot.ProductBackItemId = ProductBackItem.ProductBackItemId
		where ProductBackId = @I_PKId 
		
		delete ProductBackItem where ProductBackId = @I_PKId 
		
		delete ProductBack where ProductBackId = @I_PKId 
	Commit Tran

	--将所做的删除写入修改历史中
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = 'ProductBack',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

END