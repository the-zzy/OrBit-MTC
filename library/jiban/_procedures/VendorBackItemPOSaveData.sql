
-- =============================================
-- Author:		<neil>
-- Create date: <02 17 2017 10:02AM>
-- Description:	为VendorBackItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorBackItemPOSaveData]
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
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@ProductId  char(12)='',
@BackQty decimal(18,4)=0,
@RealBackQty decimal(18,4)=0,
@ProductName nvarchar(50)='',
@ProductDescription nvarchar(50)='',
@ItemSequence  varchar(20)='',
@POName nvarchar(50)='',
@POId char(12)='',
@POItemId char(12)='',
@ModifyDate datetime=null

--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData
	
	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
 
	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='VendorBackItem'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END

 	--检查当前状态是否允许编辑
	if not exists(select 1 from VendorBack where VendorBackId=@I_ParentPKId and VendorBackStates='10')
    BEGIN
		SET @I_ReturnMessage = 'ServerMessage:退货单当前状态不允许编辑，请确认!'
		RETURN -1
	END
	 
	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select VendorBackItemId from VendorBackItem 
		where  VendorBackId= @I_ParentPKId AND ProductId=@ProductId and VendorBackItemId  != @I_PKId )		
	begin
		set @I_ReturnMessage='ServerMessage:品号重复!'
		return -1
	END
	if exists(select VendorBackItemId from VendorBackItem 
		where  VendorBackId= @I_ParentPKId AND POItemId=@POItemId and VendorBackItemId  != @I_PKId )		
	begin
		set @I_ReturnMessage='ServerMessage:采购订单行重复!'
		return -1
	END
	  
	  
	IF ISNULL(@BackQty , 0 ) <= 0
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:输入的退货数必须大于零，当前 ['+CAST(@BackQty AS VARCHAR)+']'
		RETURN -1
	END

	DECLARE @MostBackQty DECIMAL(18,4) --最多可退货数
	SELECT @MostBackQty=ItemQtyReceived-ItemQtyRejected FROM dbo.POItem WHERE POItemId=@POItemId

	IF ISNULL(@BackQty , 0 ) >ISNULL(@MostBackQty,0)
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:输入的退货数量['+CAST(@BackQty AS VARCHAR)+']不能大于改采购订单【'+@POName+'】行最多可退货数 ['+CAST(@MostBackQty AS VARCHAR)+']'
		RETURN -1
	END

	DECLARE @IsScanToItem BIT=0 --是否扫描产生明细
	SELECT @IsScanToItem=IsScanToItem FROM vendorback WHERE VendorBackId=@I_ParentPKId
	IF ISNULL(@IsScanToItem , 0 ) = 1
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:该退货单由扫描产生明细，不允许操作！'
		RETURN -1
	END

    if not exists(SELECT VendorBackItemId FROM VendorBackItem WHERE VendorBackItemId=@I_PKId)
	begin
		--生成入库单行号
		if exists(select 1 from VendorBackItem where VendorBackId=@I_ParentPKId)
			SELECT
				@ItemSequence = RIGHT('000'+CAST(CAST(MAX(ItemSequence)+1 AS INT) as varchar),6)
			FROM VendorBackItem
			WHERE VendorBackId = @I_ParentPKId
		else
			set @ItemSequence = RIGHT('000'+CAST(1 as varchar),6)

		Insert into VendorBackItem(
				 VendorBackItemId,
				 VendorBackId,
				 ItemSequence,
				 POId,
				 POItemId,
				 ProductId,
				 BackQty)
			VALUES(
				 @I_PKId,
				 @I_ParentPKId,
				 @ItemSequence,
				 @POId,
				 @POItemId,
				 @ProductId,
				 @BackQty)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
		--如果已有实际退货数量，则禁止修改
		IF EXISTS(SELECT 1 FROM dbo.VendorBackItem WHERE VendorBackItemId=@I_PKId AND RealBackQty>0)
		BEGIN
			SET @I_ReturnMessage='ServerMessage:当前所选行，已有实际退货数量，禁止修改！'
			RETURN -1
		END 
			
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		Update VendorBackItem set 
			ProductId=@ProductId,
			POId=@POId,
			POItemId=@POItemId,
			BackQty =@BackQty,
			ModifyDate=GETDATE()
		WHERE VendorBackItemId=@I_PKId

		set @ModifyType='Update'
		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

    --最后将所做的修改入修改历史中
	if @FieldsChanged<>''
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = @ModifyObject,
			@TablePKId = @I_PKId ,
			@ModifyType = @ModifyType,
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

	return 0

END



