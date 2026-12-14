
-- =============================================
-- Author:		<neil>
-- Create date: <02 17 2017 10:02AM>
-- Description:	删除VendorBackItem表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorBackItemPODeleteData]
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

	--检查单据
	IF NOT EXISTS(SELECT 1 FROM dbo.VendorBack WHERE VendorBackId=@I_ParentPKId AND VendorBackStates='10')
	BEGIN
		SET @I_ReturnMessage='ServerMessage:当前退货单的状态不是待审核状态，不能删除明细行，请检查！'
		RETURN -1
	END 

	--如果已经有了实际退货数量，则禁止删除
	IF EXISTS(SELECT 1 FROM dbo.VendorBackItem WHERE VendorBackId=@I_PKId AND RealBackQty>0)
	begin
		SET @I_ReturnMessage='ServerMessage:当前所选择行，已经有实际退货数据，不能删除！'
		RETURN -1
	END 

	DECLARE @IsScanToItem BIT=0 --是否扫描产生明细
	SELECT @IsScanToItem=IsScanToItem FROM vendorback WHERE VendorBackId=@I_ParentPKId
	IF ISNULL(@IsScanToItem , 0 ) = 1
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:该退货单由扫描产生明细，不允许操作！'
		RETURN -1
	END
	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'VendorBackItem',@I_PKId,@FieldsChanged output

	delete VendorBackItem where VendorBackItemId = @I_PKId 

	--将所做的删除写入修改历史中
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = 'VendorBackItem',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

END



