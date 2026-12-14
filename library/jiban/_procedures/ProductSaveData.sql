
-- =============================================
-- Author:		<OrBit Team Jack>
-- Create date: <2008.8.8>
-- Description:	保存Product的数据，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[ProductSaveData]  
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
@I_Parameter nvarchar(100)='',			--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
@ProductName nvarchar(50)='',
@ProductRootId	char(12)='',
@ProductRevision	nvarchar(20)='',
@ProductTypeId char(12)='',
@ProductType nvarchar(50)='',
@ProductFamilyId	char(12)='',
@ProductFamilyName	nvarchar(100)='',
@EngDesc VARCHAR(500)='',
@ProductDescription	nvarchar(1000)='',
@UsageUOMId char(12)='',--使用单位
@UsageUOM char(10)='',
@PurchaseUOMId char(12)='',--采购单位
@PurchaseUOM char(10)='',
@IsActivity	bit=1,
@IsDefaultProduct bit=1,
@DataStatus char(1)='', 
@IsLock bit=0,
@DefinitionModel nvarchar(50)='',  ---自定义机型

@CustomerPN nvarchar(50)='',
@StandardCost float=null,
@CurrentCost float=null,
@Weight float=null,
@NetWeight float=null,
--@BOMId char(12)='',
--@BOMName nvarchar(50)='',
@WorkflowName nvarchar(50)='',
@SecWorkflowName NVARCHAR(50)='',
@CustomerId char(12)='',
@CustomerName nvarchar(100)='',
@IsExceedPicking bit=1 ,
@SafeStorageTime int=0,
@AQLQualityStandard nvarchar(50) = '',
@CheckLevelCode nvarchar(50) = '',
@ProductBarcodeId char(12)='',
@ProductBarcode nvarchar(50) = '',
@SideCountId char(1)='',
@SideCount nvarchar(50)='',
@MakeupNumber char(4)='',
@ProductSNRuleId char(12)='',
@ProductSNLabelId char(12)='',
@ProductSNRuleName nvarchar(50) = '',
@ProductSNLabelName nvarchar(50) = '',
@BoxSNRuleId char(12)='',
@BoxSNRuleName nvarchar(50) = '',
@BoxSNLabelName  nvarchar(50) = '',
@BoxSNLabelId char(12)='',
@BoxLotQty int=0,
@PalletBoxQty int =0,
@AgeTestTime decimal(18)=0,
@MACQty  int =0,
@RepairQty int =0,
@FGWeightMax decimal(18)=0 ,
@FGWeightMin decimal(18)=0 ,
@IsFGWeight char(1)='',
@ProductFIFOId char(1)='',
@ProductFIFO nvarchar(10)='',
@MachineModel nvarchar(50)='',
@SinglePack char(1)='',
@ModifyDate datetime=null,
@IsBoxWeight char(1)='',
@BoxWeightMax decimal(18,2)=0,
@BoxWeightMin decimal(18,2)=0,
@BSidePoint INT=0,
@XiaoMiTagId NVARCHAR(50),
@EMCC NVARCHAR(50),
@Device_Id NVARCHAR(50),
@HTCPONE nvarchar(50)='',
@HTCPTWO nvarchar(50)='',
@DDR nvarchar(50)='',
@country NVARCHAR(20)='',
@rokup NVARCHAR(50)='',
@ModifyPassword NVARCHAR(50) = ''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	--初始化一些变量

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)
	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
	declare @WorkflowId char(12)=''
	declare @WorkflowRevision nvarchar(100)
	DECLARE @SecWorkFlowid VARCHAR(12)=''

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='Product'
	set @ModifyType =''
	set @WorkflowId=''


	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END
    if ltrim(@ProductRootId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END
    SET @WorkflowId =''
	if @WorkflowName<>''
	begin
		set @WorkflowRevision=RIGHT(@WorkflowName,3)
		set @WorkflowName=SUBSTRING(@WorkflowName,0, len (@WorkflowName)-3)
		select @WorkflowId=WorkflowId from Workflow 
		inner join WorkflowRoot on WorkflowRoot.WorkflowRootId=Workflow.WorkflowRootId
		where WorkflowRoot.WorkflowName=@WorkflowName and Workflow.WorkflowRevision=@WorkflowRevision
	end
	--各种规则检查段开始
	--判断是否有命名冲突
	--if exists(select ProductRootId from ProductRoot where ProductName=@ProductName and ProductRootId != @ProductRootId)
	--begin
	--	set @I_ReturnMessage='NamingConflicts'
	--	set @I_ExceptionFieldName='ProductName'
	--	return -1
	--end
	if exists(select ProductId from Product where ProductRevision=@ProductRevision and ProductId <> @I_PKId
			  And ProductRootId = @ProductRootId)
	begin
		set @I_ReturnMessage='NamingConflicts'
		set @I_ExceptionFieldName='ProductRevision'
		return -1
	END
    
	IF @WorkflowName <> @SecWorkflowName
	BEGIN
       SELECT @SecWorkFlowid = DefaultWorkflowId FROM dbo.WorkflowRoot WHERE WorkflowName = @SecWorkflowName
	END
    ELSE
    BEGIN
      SET @SecWorkFlowid = @WorkflowId
	end

    IF EXISTS ( SELECT 1 FROM dbo.Product WHERE ProductId = @I_PKId AND ( SideCount <> @SideCountId OR MakeupNumber <> @MakeupNumber ) ) AND @ModifyPassword <> '199567'
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:修改密码错误，不允许修改!';
        RETURN -1;
    END;


	IF LEN(ISNULL(@EngDesc,''))>300
		SET @EngDesc=LEFT (@EngDesc,300)
	--规则检查段结束

	--判断是否是新增的记录
	if not exists(select ProductId from Product where ProductId=@I_PKId)
	begin		
		set @I_ReturnMessage='ServerMessage:不允许新建!'
		return -1

		--判断是否要增加ProductRoot
		if @ProductRootId=''
		begin
			--申请主PK
			EXEC	[dbo].[SysGetObjectPKId]
					@ObjectName = 'ProductRoot',
					@PKID=@ProductRootId OUTPUT	

			Insert into ProductRoot (
					ProductRootId,
					ProductName,
					DefaultProductId,
					ProductFamilyId
					)
				values(
					@ProductRootId,
					@ProductName,
					@I_PKId,
					@ProductFamilyId
					)
		end

		--新增
		--执行主表的Insert
		Insert into Product (
				ProductId,
				ProductRootId,
				ProductRevision,
				ProductTypeId,SecWorkFlowid,
				ProductDescription
				) 
			values(
				@I_PKId,
				@ProductRootId,
				@ProductRevision,
				@ProductTypeId,@SecWorkFlowid,
				@ProductDescription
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

		--自动保存采集项默认规则
		declare @Product_CollectSettingId char(12)=''
		declare @Product_CollectSettingCheckId char(12)=''
		declare @SMTProductName nvarchar(50)='' 
	    declare @ASSYProductName nvarchar(50)='' 

		
		---begin tran
			update ProductRoot set 
				--ProductName=@ProductName,
				--
			XiaoMiTagId	=@XiaoMiTagId ,
			EMCC =@EMCC ,
			Device_Id	=@Device_Id ,
			Country=@country,
			ROKUPId=@rokup,
			
				HTCPONE=@HTCPONE,
	            HTCPTWO= @HTCPTWO,
				DDR =@DDR,
				--
				ProductFamilyId=@ProductFamilyId
			where ProductRootId=@ProductRootId
		--commit tran

		--begin tran
			update Product set
			    DefinitionModel=@DefinitionModel,
				CustomerPN=@CustomerPN ,
				StandardCost=@StandardCost ,
				CurrentCost=@CurrentCost ,
				Weight=@Weight ,
				NetWeight=@NetWeight,
				--BOMId=@BOMId,
				WorkflowId=@WorkflowId,SecWorkFlowid = @SecWorkFlowid,
				CustomerId=@CustomerId,
				MachineModel=@MachineModel,
				IsExceedPicking = @IsExceedPicking,
				SafeStorageTime=@SafeStorageTime,
				CheckLevelCode = @CheckLevelCode,
				AQLQualityStandard = @AQLQualityStandard,
				ProductBarcodeId=@ProductBarcodeId,
				SideCount=@SideCountId,
				MakeupNumber=@MakeupNumber,
				ProductSNRuleId=@ProductSNRuleId,
				ProductSNLabelId=@ProductSNLabelId,
				BoxSNRuleId=@BoxSNRuleId,
				BoxSNLabelId=@BoxSNLabelId,
				BoxLotQty=@BoxLotQty,ModifyDate = GETDATE(),
				PalletBoxQty=@PalletBoxQty,
				AgeTestTime=@AgeTestTime,
				MACQty=@MACQty,
				RepairQty=@RepairQty,
				FGWeightMax=@FGWeightMax ,
				FGWeightMin=@FGWeightMin ,
				IsFGWeight=@IsFGWeight,
				ProductFIFO=@ProductFIFOId,
				SinglePack=@SinglePack,
				IsBoxWeight=@IsBoxWeight,
				BoxWeightMax=@BoxWeightMax,
				BoxWeightMin=@BoxWeightMin,
				BSidePoint=@BSidePoint,
				EngDesc = ISNULL(@EngDesc,'')
			where ProductId = @I_PKId 
		--commit tran 

		set @ModifyType='Update'

		----获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

	--最后将所做的修改写入修改历史中
	--if @FieldsChanged<>''	
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = @ModifyObject,
			@TablePKId = @I_PKId ,
			@ModifyType = @ModifyType,
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

	return 0
    
END























