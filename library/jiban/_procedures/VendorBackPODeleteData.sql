
-- =============================================
-- Author:		<neil>
-- Create date: <02 17 2017 10:02AM>
-- Description:	删除VendorBack表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorBackPODeleteData]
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

	IF NOT EXISTS(SELECT 1 FROM dbo.VendorBack WHERE VendorBackId=@I_PKId AND VendorBackStates='10')
	BEGIN
		SET @I_ReturnMessage='ServerMessage:当前退货单状态不是待审核状态，不能删除！'
		RETURN -1
	END 

	--如果已经建立了退货单明细行，则禁止删除
	IF EXISTS(SELECT 1 FROM dbo.VendorBackItem WHERE VendorBackId=@I_PKId)
	BEGIN
		SET @I_ReturnMessage='ServerMessage:当前退货单已经创建了退货单明细行，不能删除！如果要删除单据，请先删除明细行，再删除单据！'
		RETURN -1
	END 

	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'VendorBack',@I_PKId,@FieldsChanged output

	delete VendorBack where VendorBackId = @I_PKId 

	--将所做的删除写入修改历史中
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = 'VendorBack',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

END



