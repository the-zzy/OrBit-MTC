
-- =============================================
-- Author:		<neil>
-- Create date: <02 17 2017 10:02AM>
-- Description:	为VendorBack创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorBackPOSaveData]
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
@VendorBackName  nvarchar(50)='',
@VendorId  char(12)='',
@VendorBackDate  datetime=null,
@CreateUserName  nvarchar(50)='',
@CreateDate datetime=null,
@VendorName nvarchar(50) = '',
@WareHouseId char(12)='',
@WareHouseName nvarchar(50)='',
@ApproveDate datetime = null,
@VendorBackStates varchar(20)='',
@VendorBackType varchar(20)='',
@ApproveUserName nvarchar(50)='',
@VendorBackDescription nvarchar(50)='',
@FactoryId char(12)='',
@FactoryName nvarchar(50)='',
@ConfirmUserName nvarchar(50)='',
@ConfirmDate datetime=NULL,
@IsScanToItem BIT=0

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
	set @ModifyObject='VendorBack'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

    if not exists(SELECT VendorBackId FROM VendorBack WHERE VendorBackId=@I_PKId)
	begin
	    
		declare	@NewSN nvarchar(30) 
		set @NewSN=''
		
        EXEC [dbo].[Txn_BillNewSN]
			@BillName = N'VendorBack',
			@NewSN = @NewSN OUTPUT

		if ltrim(@NewSN)=''
		begin
			set @I_ReturnMessage='No Bill SN'
			return -1
		end

		Insert into VendorBack(
				 VendorBackId,
				 VendorBackName,
				 VendorBackDescription,
				 VendorBackType,
				 VendorId,
				 FactoryId,
				 WorkcenterId,	 
                 CreateUserID,
				 IsScanToItem
			)Values(
				 @I_PKId,
				 @NewSN,
				 @VendorBackDescription,
				 '01',
				 @VendorId,
				 @FactoryId,
				 @WareHouseId,	 
				 @I_OrBitUserId,
				 @IsScanToItem)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
		--非创建状态，不允许修改
		if exists(select 1 from VendorBack where VendorBackId=@I_PKId and VendorBackStates<>'10')
		begin
			set @I_ReturnMessage='ServerMessage:退货单当前状态不允许修改!'
			return -1
		END
        
		--如果已经有扫描记录，则禁止修改
	    IF EXISTS(SELECT 1 FROM dbo.VendorBackItem WHERE VendorBackId=@I_PKId AND RealBackQty>0)
		BEGIN
			SET @I_ReturnMessage='ServerMessage:当前退货单已经有实际退货数据，不能修改退货单！'
			RETURN -1
		END 

		--如果已经创建了退货单明细行，则不能修改供应商Id,因为采购订单号是通过供应商Id过滤的
		IF EXISTS(SELECT 1 FROM dbo.VendorBackItem WHERE VendorBackId=@I_PKId)
		BEGIN
			IF @VendorId<>(SELECT TOP 1 ISNULL(VendorId,'') FROM dbo.VendorBack WHERE VendorBackId=@I_PKId)
			BEGIN
				SET @I_ReturnMessage='ServerMessage:当前退货单已经建立了退货单明细行，不能修改供应商名称，请检查！'
				RETURN -1            
			END 
		END 

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		Update VendorBack set 
			VendorId=@VendorId,
			WorkcenterId=@WareHouseId,
			FactoryId=@FactoryId,
			IsScanToItem=@IsScanToItem,
			ModifyDate=GETDATE()	
		WHERE VendorBackId=@I_PKId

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



