
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryItemSaveData]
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
@VendorDeliveryId  char(12)='',
@POId  char(12)='',
@POItemId  char(12)='',
@ProductId  char(12)='',
@ItemQtyDelivery  decimal(18,4)=0,
@ItemQtyReceived  decimal(18,4)=0,	 
@ItemQtyRejected  decimal(18,4)=0, 	 
@ItemQtyPrinted  decimal(18,4)=0,	 
@StandardQtyOfLot  decimal(18,4)=0,
@StandardLotQtyOfBox  int=0,
@POName nvarchar(100)='',	
@ProductDescription nvarchar(200)='',
@ProductName nvarchar(10)='',
@NStartedQty  decimal(18,4)=0,
@ReceivedQty decimal(18,4)=0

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
	set @ModifyObject='VendorDeliveryItem'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	if not exists(SELECT 1 FROM POItem where POItemId=@POItemId and POId=@POId)
	begin
	    set @I_ReturnMessage='Not exists PoItem'
		return -1
	end

	--如果为SRM送货单，则不允许删除
	if exists(select 1 from VendorDelivery where VendorDeliveryId=@I_ParentPKId and IsSRM=1)
	begin
		set @I_ReturnMessage='ServerMessage:此送货单为 SRM 创建的送货单，不允许新建或者修改!'
		return -1
	end
	
	if not exists(SELECT 1 FROM VendorDelivery where VendorDeliveryStatus='10' AND VendorDeliveryId=@I_ParentPKId )
	begin
	    set @I_ReturnMessage='ServerMessage:送货单已经审核，不允许新增或修改送货项目!'
		return -1
	end

	if exists(SELECT 1 FROM VendorDeliveryItemLot where VendorDeliveryItemId=@I_PKId)
	begin 
		if exists(SELECT 1 FROM VendorDeliveryItem WHERE VendorDeliveryItemId=@I_PKId AND ProductId<>@ProductId)
		begin
			set @I_ReturnMessage='ServerMessage:已启动批号，不能修改【产品编码】！'
			return -1
		end 
	end
	
	if exists(SELECT 1 FROM (SELECT SUM(LotQty) AS Itemqty, VendorDeliveryItemId
					   FROM          dbo.VendorDeliveryItemLot
					   WHERE      (VendorDeliveryItemId = @I_PKId)
					   GROUP BY VendorDeliveryItemId) AS t1
	WHERE     (Itemqty > @ItemQtyDelivery))
	begin 
		set @I_ReturnMessage ='ServerMessage:[本次送货数量]不能小于[项目已启动标签总数量]'
		return -1
	end
	
	----最大可送货数量
	declare @TMaxQty int
	set @TMaxQty=0

	-------------------------采购计划数     -    单据送货数 
	SELECT    @TMaxQty=  ISNULL(dbo.POItem.ItemQtyRequired, 0)+ISNULL(dbo.POItem.ItemQtyRejected, 0) - ISNULL(t1.qty, 0) + ISNULL(t2.qty,0)
	FROM         dbo.POItem LEFT OUTER JOIN (SELECT     POItemId, SUM(ISNULL(ItemQtyDelivery, 0)) AS qty
								FROM          dbo.VendorDeliveryItem where POItemId= @POItemId 
								and VendorDeliveryItemId<>@I_PKId
								GROUP BY POItemId ) AS t1 ON dbo.POItem.POItemId = t1.POItemId
	LEFT OUTER JOIN (SELECT     POItemId,SUM(ISNULL(DeliveryBackQty, 0)) AS qty
								FROM          dbo.VendorDeliveryBackItem 
								inner join VendorDeliveryBack on VendorDeliveryBackItem.VendorDeliveryBackId=VendorDeliveryBack.VendorDeliveryBackId 
								where POItemId= @POItemId and VendorDeliveryBackItemId<>@I_PKId and VendorDeliveryBack.DeliveryBackStatus='20' 
								GROUP BY VendorDeliveryBackItem.POItemId ) AS t2 ON dbo.POItem.POItemId = t1.POItemId
	WHERE     (dbo.POItem.POItemId = @POItemId)
	GROUP BY dbo.POItem.ItemQtyRequired,dbo.POItem.ItemQtyRejected, t1.qty ,t2.qty

    ----验证本次可送货数量
	if(@ItemQtyDelivery>@TMaxQty)
	begin
		set @I_ReturnMessage='ServerMessage:[本次送货数]不能超过最大送货数['+convert(nvarchar,@TMaxQty)+']'
		return -1
	end 
	
	declare @DeliveryUOMId char(12)
	set @DeliveryUOMId=''

	select @DeliveryUOMId=PurchaseUOMId from POItem where POItemId=@POItemId

    if not exists(SELECT VendorDeliveryItemId FROM VendorDeliveryItem WHERE VendorDeliveryItemId=@I_PKId)
	begin
		if exists(SELECT 1 FROM VendorDeliveryItem where POItemId=@POItemId and POId=@POId and VendorDeliveryId=@I_ParentPKId)
		begin
			set @I_ReturnMessage='exists VendorDeliveryItem'
			return -1
		end 
		
		Insert into VendorDeliveryItem(
				VendorDeliveryItemId,
				VendorDeliveryId,
				POId,
				POItemId,
				ProductId,
				ItemQtyDelivery,
				DeliveryUOMId)
			values(
				@I_PKId,
				@I_ParentPKId,
				@POId, 
				@POItemId,
				@ProductId,
				@ItemQtyDelivery,
				@DeliveryUOMId)
				  
		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
		--获更新前的记录		
		if  exists(SELECT 1 FROM VendorDeliveryItem where POItemId=@POItemId and POId=@POId and VendorDeliveryItemId<>@I_PKId 
			and VendorDeliveryId=@I_ParentPKId)
		begin
			set @I_ReturnMessage='exists VendorDeliveryItem'
			return -1
		end 
				
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		Update VendorDeliveryItem set  
			POId=@POId,
			POItemId=@POItemId,
			ProductId=@ProductId,
			ItemQtyDelivery=@ItemQtyDelivery,
			DeliveryUOMId=@DeliveryUOMId
		WHERE     (dbo.VendorDeliveryItem.VendorDeliveryItemId = @I_PKId) 
  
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