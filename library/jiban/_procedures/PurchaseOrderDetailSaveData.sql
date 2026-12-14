
-- =============================================
-- Author:		<administrator>
-- Create date: <11 17 2015 10:15AM>
-- Description:	为PurchaseOrderDetail创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PurchaseOrderDetailSaveData]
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
@PurchaseProduct  CHAR(12)='',
@PurchaseProductId CHAR(12)='',
@Configure  nvarchar(500)='',
@PurchaseQty  int=0,
@PurchaseUnit  char(12)='',
@UnitPrice  decimal(18,2)=0,	 
@Remarks  nvarchar(200)='',
@PurchaseProductNM NVARCHAR( 20)='',
@PurchaseProductSPC NVARCHAR( 20)='',
@purchaseRequisition NVARCHAR( 20)='',
@UseDepartment nvarchar(100)='',
@purchaseRequisitionId CHAR(12)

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
	set @ModifyObject='PurchaseOrderDetail'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	 if exists(select PurchaseOrderDetailId from PurchaseOrderDetail 
		where PurchaseProduct=@PurchaseProductId and PurchaseOrderDetailId  != @I_PKId AND PurchaseOrderId=@I_ParentPKId)		
		begin
			set @I_ReturnMessage='ServerMessage:该项目已经存在于列表中!'
			set @I_ExceptionFieldName='PurchaseProduct'
			return -1
		end
	--	---验证采购对应的数量不能超过请购单的数量
		DECLARE @purchSumqty INT  ---得到已经分配的数量
          DECLARE @QingGouQty INT      
         
    if not exists(SELECT PurchaseOrderDetailId FROM PurchaseOrderDetail WHERE PurchaseOrderDetailId=@I_PKId)
		begin
		
		SELECT @purchSumqty=SUM(PurchaseQty) FROM PurchaseOrderDetail WHERE purchaseRequisitionId =@purchaseRequisitionId
		IF @purchSumqty IS NULL SET @purchSumqty=0

        SELECT @QingGouQty=ApplyQty  FROM dbo.PUROFAssets WHERE PUROFAssetsId =@purchaseRequisitionId
		IF @QingGouQty<@purchSumqty+@PurchaseQty
		 BEGIN
		    set @I_ReturnMessage='ServerMessage:采购数量已超出请购单上的数量!'
	   SET @I_ExceptionFieldName='PurchaseQty'
	   
		return -1
         END
		 IF   @QingGouQty=@purchSumqty+@PurchaseQty  ---相等则更新单据状态
		 BEGIN
		     BEGIN TRAN
			 UPDATE dbo.PUROFAssets SET isuse ='1' WHERE PUROFAssetsId =@purchaseRequisitionId
             COMMIT TRAN 
		  
         END 
	 

   ---再次判断依据中指定的设备编号是不是采购中指定的编号
	  --   DECLARE @readequipmentid CHAR( 12)
		 --SELECT @readequipmentid=PUROFAssets.ApplyEquipmentId FROM dbo.PUROFAssets WHERE PUROFAssetsId =@purchaseRequisitionId 
		 --IF UPPER(@readequipmentid)<>UPPER(@PurchaseProductId)
		 -- BEGIN
		 --   set @I_ReturnMessage='ServerMessage:请购单指定的设备编码与当前的指定的不是同一个!'
	  --    SET @I_ExceptionFieldName='purchaseRequisition'
	   
		 
		 -- RETURN -1
   --       end
		Insert into PurchaseOrderDetail(
				 PurchaseOrderDetailId,
				 PurchaseOrderId,
				 PurchaseProduct,
				 PurchaseQty,
				 UnitPrice,
				 Remarks,
				 purchaseRequisitionId
      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @PurchaseProductId,
 
				 @PurchaseQty,
				 @UnitPrice,
				 @Remarks,
				 @purchaseRequisitionId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
			 --BEGIN TRAN  ---把请购单的状态更新
			 -- UPDATE dbo.PUROFAssets  SET isuse='1' WHERE PUROFAssetsId =@purchaseRequisitionId
    --         COMMIT TRAN
             
		end
        else
		begin
		   ---读当前数量
		   DECLARE @readqty INT 
		   SELECT @readqty=PurchaseQty FROM PurchaseOrderDetail WHERE PurchaseOrderDetailId=@I_PKId 
		   IF @readqty IS NULL SET @readqty=0
		    IF @readqty<>@PurchaseQty
			begin
	      SELECT @purchSumqty=SUM(PurchaseQty) FROM PurchaseOrderDetail WHERE purchaseRequisitionId =@purchaseRequisitionId AND PurchaseOrderDetailId<>@I_PKId 
		 IF @purchSumqty IS NULL SET @purchSumqty=0
		 ---如果修改则重新计算
        SELECT @QingGouQty=ApplyQty  FROM dbo.PUROFAssets WHERE PUROFAssetsId =@purchaseRequisitionId
		IF @QingGouQty<@purchSumqty+@PurchaseQty
		 BEGIN
		    set @I_ReturnMessage='ServerMessage:采购数量已超出请购单上的数量!'
	   SET @I_ExceptionFieldName='PurchaseQty'
	   
		return -1
         END
		 IF   @QingGouQty=@purchSumqty+@PurchaseQty  ---相等则更新单据状态
		 BEGIN
		     BEGIN TRAN
			 UPDATE dbo.PUROFAssets SET isuse ='1' WHERE PUROFAssetsId =@purchaseRequisitionId
             COMMIT TRAN 
		  
         END
		 end 

	 
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update PurchaseOrderDetail set 
 
			    PurchaseQty=@PurchaseQty,
			    UnitPrice=@UnitPrice,
			    Remarks=@Remarks  WHERE PurchaseOrderDetailId=@I_PKId
				 --BEGIN TRAN  ---把请购单的状态更新
			  --UPDATE dbo.PUROFAssets  SET isuse='1' WHERE PUROFAssetsId =@purchaseRequisitionId
     --        COMMIT TRAN
			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		 end

    	--最后将所做的修改入修改历史中
		if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_ParentPKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0

END