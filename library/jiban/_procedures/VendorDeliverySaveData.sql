
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:53AM>
-- Description:	为VendorDelivery创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliverySaveData]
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
@VendorDeliveryName nvarchar(50)='',
@VendorDeliveryDescription nvarchar(100)='',
@VendorId char(12)='',
@VendorDeliveryStatus char(2)='',
@Driver nvarchar(50)='',
@Truck nvarchar(50)='',
@DeliveryPlanDate datetime=null,
@VendorName	nvarchar(100)='',
@DeliveryTrueDate datetime=null,
@ApproveUserName nvarchar(100)='',	 
@ApproveDate datetime=null,
@PrintUser nvarchar(50)='', 	
@CreateUserName nvarchar(50)='',	
@CreateDate datetime=null,
@IsSRM nvarchar(50)=''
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
	set @ModifyObject='VendorDelivery'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

    if not exists(SELECT VendorDeliveryId FROM VendorDelivery WHERE VendorDeliveryId=@I_PKId)
	begin
		declare @NewSN nvarchar(30) 
		declare @SNHead nvarchar(30)
		declare @SNLen int
		
		set @SNLen=6
		set @NewSN=''
		set @SNHead=CONVERT(varchar(6),GETDATE(),12)
		
        EXEC [dbo].[Txn_BillNewSN]
			@BillName = N'VendorDelivery',
			@SNHead=@SNHead,
			@SNLen=@SNLen,
			@NewSN = @NewSN OUTPUT
		
		if LTRIM(@NewSN)=''
		begin
			set @I_ReturnMessage='No Bill SN'
			return -1
		end
		
		Insert into VendorDelivery(
				 VendorDeliveryId,
				 VendorDeliveryName,
				 VendorDeliveryDescription,
				 VendorDeliveryType,
				 VendorId,				 
				 DeliveryPlanDate,
				 Driver,
				 Truck,
				 CreateUserId
			)Values(
				 @I_PKId,
				 @NewSN,
				 @VendorDeliveryDescription,
				 'VD',
				 @VendorId,  
				 @DeliveryPlanDate,
				 @Driver,
				 @Truck,
				 @I_OrBitUserId)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
		--如果为SRM送货单，则不允许删除
		if exists(select 1 from VendorDelivery where VendorDeliveryId=@I_PKId and IsSRM=1)
		begin
			set @I_ReturnMessage='ServerMessage:此送货单位 SRM 创建的送货单，不允许修改!'
			return -1
		end

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

        declare @ABillStatus nvarchar(2)
        set @ABillStatus=''

        --------获取单据当前状态
        SELECT @ABillStatus=VendorDeliveryStatus From VendorDelivery where VendorDeliveryId=@I_PKId

        if left(@ABillStatus,1)='2' 
		begin
			set @I_ReturnMessage='The current document approved, cannot update.' --当前单据已审核，不能更新.
			return -1
		end

		if left(@ABillStatus,1)<>'1' 
		begin
			set @I_ReturnMessage='Documents have been performed, cannot update.'--单据已经执行，不能更新
			return -1
        end

        if exists(SELECT 1 FROM   dbo.VendorDeliveryItem where VendorDeliveryId = @I_PKId)
        begin          
			if not exists(SELECT 1 FROM         dbo.VendorDeliveryItem RIGHT OUTER JOIN
						dbo.PO ON dbo.VendorDeliveryItem.POId = dbo.PO.POId
				WHERE     (dbo.VendorDeliveryItem.VendorDeliveryId = @I_PKId) AND (dbo.PO.VendorId = @VendorId))
			begin
					set @I_ReturnMessage='ServerMessage:单头供应商与明细供应商不一致！'--单据已经执行，不能更新
				return -1
			end

        end

		Update VendorDelivery set 
			VendorDeliveryDescription=@VendorDeliveryDescription,
			VendorId=@VendorId,
			DeliveryPlanDate=@DeliveryPlanDate
		WHERE VendorDeliveryId=@I_PKId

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