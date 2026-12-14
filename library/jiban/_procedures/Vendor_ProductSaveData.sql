
-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<保存Vendor_Product，支持Insert以
-- 及Update以及规则检查>
-- =============================================
CREATE PROCEDURE[dbo].[Vendor_ProductSaveData] 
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

--以上12个变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
@Vendor_ProductId char(12) ='',
@ProductId char(12)='',
@ProductName nvarchar(100)='',
@PurchaseUOM nvarchar(50)='',
@Vendor_ProductKey nvarchar(50)='',
@ProductDescription nvarchar(100)='', 
@labelPositionid  nvarchar(12)='',
@Labelname  nvarchar(50),
@PurchaseUOMId char(12)='',
@RefPrice float=NULL,
@PriceUOMId char(12)='',
@PriceUOM nvarchar(50)='',
@StandardQtyOfLot decimal(18,4)=0,
@StandardLotQtyOfBox int=0,	 
@ReceiveModeID char(1)='0', 
@ReceiveMode nvarchar(1)='0',
@IQCTypeID char(1)='', 
@IQCType nvarchar(50)='0',
@SamplingRatio int=0



AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	SET NOCOUNT ON;
	
	--初始化一些变量

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
	declare @labelvendorid nvarchar(12)


	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='Vendor_Product'   --这里必须要是当前操作的表名
	set @ModifyType =''

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end 

	--如果为抽检方式
	if @IQCTypeID='2'
	begin 
		if @SamplingRatio=0 or LEN(@SamplingRatio)=0 or @SamplingRatio is null
		begin
			set @I_ReturnMessage='ServerMessage:抽检必须输入抽检比例!'
			return -1
		end 
	end
	select @labelvendorid = vendorid from LabelPosition where LabelPositionid = @labelPositionid
	if rtrim(@I_ParentPKId) <> rtrim(@labelvendorid)
	begin
	   set @I_ReturnMessage='ServerMessage:标签类别选错了不是这供应商的标签格式!'
	   return -1
	end
	

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select Vendor_ProductId from Vendor_Product where ProductId=@ProductId and VendorId=@I_ParentPKId and Vendor_ProductId  != @I_PKId AND  VendorId NOT  IN
(
'VEN1000006JQ',
'VEN1000006KE',
'VEN1000006OG',
'VEN100000792',
'VEN1000007FW',
'VEN100000AGT',
'VEN100000AI6',
'VEN100000DX7',
'VEN100000HLS'
)
)		
	begin
		set @I_ReturnMessage='ServerMessage:物料重复!'
		set @I_ExceptionFieldName='ProductName'
		return -1
	end

	--判断是否是新增的记录
	if not exists(select Vendor_ProductId from Vendor_Product where Vendor_ProductId = @I_PKId)
	begin		
		--新增
		--执行主表的Insert
		Insert into Vendor_Product(
				Vendor_ProductId,
				VendorId,
				ProductId,
				RefPrice,
				PriceUOMId, 
				StandardQtyOfLot,
				StandardLotQtyOfBox,
				Vendor_ProductKey,	 
				ReceiveMode,
				IQCType,
				SamplingRatio,
				labelpositionid,
				labelname
				) 
			values(
				@I_PKId,
				@I_ParentPKId,
				@ProductId,
				@RefPrice,
				@PriceUOMId, 
				@StandardQtyOfLot,
				@StandardLotQtyOfBox,
				@Vendor_ProductKey, 
				@ReceiveModeId,
				@IQCTypeID,
				@SamplingRatio,
				@labelPositionid,
				@labelname
				)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		--更新
		begin tran
			update Vendor_Product set
				ProductId=@ProductId,
				RefPrice=@RefPrice,
                PriceUOMId=@PriceUOMId, 
				StandardQtyOfLot=@StandardQtyOfLot,
				StandardLotQtyOfBox=@StandardLotQtyOfBox, 
				Vendor_ProductKey=@Vendor_ProductKey,
				ReceiveMode=@ReceiveModeId,
				IQCType=@IQCTypeID,
				SamplingRatio=@SamplingRatio,
				labelpositionid=@labelpositionid,
				labelname = @Labelname

			where Vendor_ProductId = @I_PKId 
		commit tran 
		  
		 --@maloc char(5)='', 
         --@DCLoc char(5)='',
         --@PCodeLoc char(5)='',
         --@qtyLoc char(5)=
		set @ModifyType='Update'


		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

	--最后将所做的修改写入修改历史中
	if @FieldsChanged<>''	
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = @ModifyObject,
			@TablePKId = @I_PKId ,
			@ModifyType = @ModifyType,
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

	return 0
END




