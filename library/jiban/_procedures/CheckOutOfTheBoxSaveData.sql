
-- =============================================
-- Author:		<administrator>
-- Create date: <11 23 2015  9:24AM>
-- Description:	为CheckOutOfTheBox创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CheckOutOfTheBoxSaveData]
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
@PurchaseOrderId  char(12)='',
@CheckOutOfTheBoxSN  nvarchar(20)='',
@EquipmentName  nvarchar(50)='',
@TypeNumber  nvarchar(20)='',
@Manufacturer  nvarchar(200)='',
@ManufacturingNumber  nvarchar(20)='',
@DateOfProduction  datetime=null,
@FactoryDate  datetime=null,
@OpeningDate  datetime=null,
@CheckSection1  nvarchar(200)='',
@CheckSectionRemark1  nvarchar(200)='',
@CheckSection2  nvarchar(200)='',
@CheckSectionRemark2  nvarchar(200)='',
@CheckSection3  nvarchar(200)='',
@CheckSectionRemark3  nvarchar(200)='',
@CheckSection4  nvarchar(200)='',
@CheckSectionRemark4  nvarchar(200)='',
@CheckSection5  nvarchar(200)='',
@CheckSectionRemark5  nvarchar(200)='',
@DataName  nvarchar(500)='',
@PurchaseOrderNO1 NVARCHAR( 20)='',
@attachment NVARCHAR( 20)='',
@Conclusion NVARCHAR( 500)='',
@CheckOutOfEquipmentId CHAR( 12)='',
@EquipmentCode NVARCHAR( 10)='',
 
@EquipmentTypeNM NCHAR( 10)='',
@SourceType NVARCHAR( 20)='',
@vendorNM NVARCHAR( 10)='' 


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
	set @ModifyObject='CheckOutOfTheBox'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end
	--IF @SourceType IS NULL OR @SourceType =''
	-- BEGIN
	-- set @I_ReturnMessage='ServerMessage:请选择源单类型'
	--		set @I_ExceptionFieldName='SourceType'
	--		return -1
 --    END
 --    IF @SourceType >'' AND @SourceType<>'空'
	--  BEGIN
	--      IF @PurchaseOrderNO1='' OR @PurchaseOrderNO1 IS NULL
 --         BEGIN
	--	    set @I_ReturnMessage='ServerMessage:请指定采购单'
			 
	--		return -1
 --         end
 --     END
 --     IF  @SourceType='空'
	--  BEGIN
	--      IF @PurchaseOrderNO1>''
 --         BEGIN
	--	    set @I_ReturnMessage='ServerMessage:源单类型为空，无需采购单'
			 
	--		return -1
 --         end
 --     end
     ---读出采购单的对应的数量
	 DECLARE @sumqty INT 
	 DECLARE @ReadPurchaseOrderId CHAR( 12)
    if not exists(SELECT CheckOutOfTheBoxId FROM CheckOutOfTheBox WHERE CheckOutOfTheBoxId=@I_PKId)
		BEGIN
 
       ---判断采购单与当有的设备选择是不是同一个
	     DECLARE @readEquipmentid CHAR(12)
		 IF @PurchaseOrderId>''
		 begin
		IF NOT EXISTS ( SELECT  PurchaseOrderDetail.PurchaseProduct FROM dbo.PurchaseOrderDetail WHERE PurchaseOrderId =@PurchaseOrderId AND PurchaseProduct=@CheckOutOfEquipmentId)
		  begin
		  set @I_ReturnMessage='ServerMessage:当前选择的设备编码没有出现在采购单中!'
		  set @I_ExceptionFieldName='EquipmentCode'
		  return -1
          
          END
          END
          	 SELECT @sumqty=PurchaseOrderDetail.PurchaseQty 
	 FROM dbo.PurchaseOrderDetail WHERE PurchaseOrderId =@PurchaseOrderId AND PurchaseProduct=@CheckOutOfEquipmentId
	 DECLARE @ReadQty INT  ---读出开箱验货单同一个采购单同一个设备号是否达到引用采购单的总数
     SELECT    @ReadQty=count(CheckOutOfTheBox.CheckOutOfEquipmentId) 
FROM      CheckOutOfTheBox INNER JOIN
                PurchaseOrderDetail ON CheckOutOfTheBox.PurchaseOrderId = PurchaseOrderDetail.PurchaseOrderId AND 
                CheckOutOfTheBox.CheckOutOfEquipmentId = PurchaseOrderDetail.PurchaseProduct
				 WHERE CheckOutOfTheBox.PurchaseOrderId =@PurchaseOrderId AND CheckOutOfTheBox.CheckOutOfEquipmentId=@CheckOutOfEquipmentId 
				 IF @ReadQty IS NULL SET @ReadQty=0
				 IF @ReadQty>=@sumqty
				  BEGIN
				  	    set @I_ReturnMessage='ServerMessage:达到采购单的数量，不能再次添加!'
						
					   SELECT @ReadPurchaseOrderId=PurchaseOrderId FROM CheckOutOfTheBox WHERE CheckOutOfTheBoxId=@i_pkid
			            BEGIN TRAN
                        UPDATE dbo.PurchaseOrder SET KaiXiangFinish ='1' WHERE PurchaseOrderId =@ReadPurchaseOrderId
                     COMMIT tran
			       return -1
                 END
		 DECLARE @SN NVARCHAR( 20)
		 EXEC OpenCheckSN @SN OUTPUT 
		Insert into CheckOutOfTheBox(
				 CheckOutOfTheBoxId,
				 PurchaseOrderId,
				 CheckOutOfTheBoxSN,
				 CheckOutOfEquipmentId,
				 Manufacturer,
				 ManufacturingNumber,
				 DateOfProduction,
				 FactoryDate,
				 OpeningDate,
				 CheckSection1,
				 CheckSectionRemark1,
				 CheckSection2,
				 CheckSectionRemark2,
				 CheckSection3,
				 CheckSectionRemark3,
				 CheckSection4,
				 CheckSectionRemark4,
				 CheckSection5,
				 CheckSectionRemark5,
				 DataName,
                attachment ,
				Conclusion,
				SourceType,
				vendorNM
      )Values(
				 @I_PKId,
				 @PurchaseOrderId,
				 @SN,
				 @CheckOutOfEquipmentId,
				 @Manufacturer,
				 @ManufacturingNumber,
				 @DateOfProduction,
				 @FactoryDate,
				 @OpeningDate,
				 @CheckSection1,
				 @CheckSectionRemark1,
				 @CheckSection2,
				 @CheckSectionRemark2,
				 @CheckSection3,
				 @CheckSectionRemark3,
				 @CheckSection4,
				 @CheckSectionRemark4,
				 @CheckSection5,
				 @CheckSectionRemark5,
				 @DataName,
				 @attachment,
				 @Conclusion,
				 @SourceType,
				 @vendorNM)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		BEGIN
        
		 DECLARE @status BIT
          SET @status =0
		    SELECT @status=CheckOutOfTheBox.Status   FROM CheckOutOfTheBox WHERE CheckOutOfTheBoxID=@I_PKId 
			IF @status='0'
			 BEGIN
			  SET @I_ReturnMessage='ServerMessage:单据已关闭不能修改!'
			  RETURN -1
             end
			      	 SELECT @sumqty=PurchaseOrderDetail.PurchaseQty 
	 FROM dbo.PurchaseOrderDetail WHERE PurchaseOrderId =@PurchaseOrderId AND PurchaseProduct=@CheckOutOfEquipmentId  
	  ---读出开箱验货单同一个采购单同一个设备号是否达到引用采购单的总数
     SELECT    @ReadQty=count(CheckOutOfTheBox.CheckOutOfEquipmentId) 
FROM      CheckOutOfTheBox INNER JOIN
                PurchaseOrderDetail ON CheckOutOfTheBox.PurchaseOrderId = PurchaseOrderDetail.PurchaseOrderId AND 
                CheckOutOfTheBox.CheckOutOfEquipmentId = PurchaseOrderDetail.PurchaseProduct
				 WHERE CheckOutOfTheBox.PurchaseOrderId =@PurchaseOrderId AND CheckOutOfTheBox.CheckOutOfEquipmentId=@CheckOutOfEquipmentId 
				 AND CheckOutOfTheBox.CheckOutOfTheBoxId!=@i_pkid
				 IF @ReadQty IS NULL SET @ReadQty=0
				 IF @ReadQty>=@sumqty
				  BEGIN
				  	    set @I_ReturnMessage='ServerMessage:达到采购单的数量，不能再次添加!'
			       SELECT @ReadPurchaseOrderId=PurchaseOrderId FROM CheckOutOfTheBox WHERE CheckOutOfTheBoxId=@i_pkid
			            BEGIN TRAN
                        UPDATE dbo.PurchaseOrder SET KaiXiangFinish ='1' WHERE PurchaseOrderId =@ReadPurchaseOrderId
                     COMMIT tran
			       return -1
                 END
	 
	    SELECT @readEquipmentid=PurchaseProductId FROM dbo.PurchaseOrder WHERE PurchaseOrderId =@PurchaseOrderId
		 IF @PurchaseOrderId>''
		 begin
		IF NOT EXISTS ( SELECT  PurchaseOrderDetail.PurchaseProduct FROM dbo.PurchaseOrderDetail WHERE PurchaseOrderId =@PurchaseOrderId AND PurchaseProduct=@CheckOutOfEquipmentId)
		  begin
		  set @I_ReturnMessage='ServerMessage:当前选择的设备编码没有出现在采购单中!'
		  set @I_ExceptionFieldName='EquipmentCode'
		  return -1
          
          END
          end
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update CheckOutOfTheBox set 
			    PurchaseOrderId=@PurchaseOrderId,
			    Manufacturer=@Manufacturer,
			    ManufacturingNumber=@ManufacturingNumber,
			    DateOfProduction=@DateOfProduction,
			    FactoryDate=@FactoryDate,
			    OpeningDate=@OpeningDate,
			    CheckSection1=@CheckSection1,
			    CheckSectionRemark1=@CheckSectionRemark1,
			    CheckSection2=@CheckSection2,
			    CheckSectionRemark2=@CheckSectionRemark2,
			    CheckSection3=@CheckSection3,
			    CheckSectionRemark3=@CheckSectionRemark3,
			    CheckSection4=@CheckSection4,
			    CheckSectionRemark4=@CheckSectionRemark4,
			    CheckSection5=@CheckSection5,
			    CheckSectionRemark5=@CheckSectionRemark5,
			    DataName=@DataName,
				attachment=@attachment,
				Conclusion=@Conclusion,
				SourceType=@SourceType,
				VendorNM=@VendorNM,
				CheckOutOfEquipmentId=@CheckOutOfEquipmentId WHERE CheckOutOfTheBoxId=@I_PKId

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