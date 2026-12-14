

-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  6:28PM>
-- Description:	删除MOSMTMount表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTMountDeleteData]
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
	
	declare @ProductId char(12)=''
	DECLARE @side NVARCHAR(20)=''
	select top 1 @ProductId=ProductId,@side=Side from SMTMount where SMTMountId = @I_PKId and IsActivity=1
	if exists(select 1 from LotOnSMT where ProductId=@ProductId AND CreateDate > '2026-01-01' AND Side=@side)
	begin
		set @I_ReturnMessage='ServerMessage:此品号的程序已经有上料记录，不允许删除!'+@ProductId
		return -1
	end

	--获取删除前的记录	
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'SMTMount',@I_PKId,@FieldsChanged output

	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	begin tran 
		delete SMTMountItemReplace where SMTMountId = @I_PKId
		delete SMTMountItem where SMTMountId = @I_PKId
		delete SMTMount where SMTMountId = @I_PKId 		 
	commit tran

	--将所做的删除写入修改历史中
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = 'SMTMount',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged
END


