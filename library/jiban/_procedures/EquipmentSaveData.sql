 
-- =============================================
-- Author:		<administrator>
-- Create date: <05 11 2010 10:51AM>
-- Description:	为Equipment创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentSaveData]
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
@EquipmentNumber nvarchar(50)='',----设备编号
@FixedAssetNumber nvarchar(50)='',
@EquipmentStatusId char(12)='',
@EquipmentStatus nvarchar(50)='',
@EquipmentSpecification nvarchar(100)='',
@EquipmentTypeId char(12)='',
@EquipmentType nvarchar(50)='',
@workshopName nvarchar(50)='',  ---使用单位，车间
@EquipmentLocation nvarchar(100)='',---安装地点
@PurchaseDate datetime =null, ---购卖时期
@Vendor nvarchar(100)='',----供应商
@WarrantyEndDate datetime =null,---保修截止日期
@ResponsibilityUser nvarchar(50) = '',---责任人
@Note nvarchar(100) = '',
@BuyPrice DECIMAL(18,2)=0,
@EquipmentNOCode NVARCHAR( 20)='',
@EquipmentName NVARCHAR( 20)='',
@EquipmentTypeNO NVARCHAR( 20)='',
@EquipmentPictrue CHAR(12)='',
@classification NVARCHAR(20)='',
@manufacturerInfor NVARCHAR( 200)='',
@EquipmentCfg NVARCHAR( 200)='',
@EquipmentNOId CHAR( 12)='',
@workshopid CHAR( 12)='',
@InstallDate DATETIME =NULL,
@ManufacturingNumber NVARCHAR( 30)='',--制造编号
@PrenetSalvage  FLOAT =0,---预计净残值
@NetSalvageRate NVARCHAR( 10)='',
@YearlyDepreciation NVARCHAR( 10)='',
@MonthDepreciation NVARCHAR( 10)='',
@ExpectedTotalProduction BIGINT =0,---预计生产产品产量
@ProductionThismonth BIGINT =0 ,---本月生产量
@SinglePieceDepreciation FLOAT =0 ,--单件折旧额
@MonthlyDepreciation FLOAT =0, ---月折旧额
@ExpectedServiceLife INT =0 ---预计使用年限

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
	set @ModifyObject='Equipment'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end


 

	--各种规则检查段开始
	--判断是否有命名冲突
	IF @EquipmentNOCode='' OR @EquipmentNOCode IS NULL
    BEGIN
	  set @I_ReturnMessage='ServerMessage:设备编码必须输入'
			set @I_ExceptionFieldName='EquipmentNOCode'
			return -1
    end

 IF @EquipmentNumber='' OR @EquipmentNumber IS NULL
 BEGIN
  set @I_ReturnMessage='ServerMessage:设备编号必须输入'
			set @I_ExceptionFieldName='EquipmentNumber'
			return -1
 END 
 IF @FixedAssetNumber>''
 BEGIN
     IF EXISTS (SELECT * FROM equipment WHERE FixedAssetNumber =@FixedAssetNumber AND EquipmentId !=@I_PKId )
	 BEGIN
	  set @I_ReturnMessage='ServerMessage:固定资产编号已经被使用!'
			set @I_ExceptionFieldName='FixedAssetNumber'
			return -1
     end

 END
 	if exists(select EquipmentId from Equipment 
		where EquipmentNumber=@EquipmentNumber and EquipmentId  != @I_PKId)		
		begin
			set @I_ReturnMessage='ServerMessage:设备编号不允许有重复'
			set @I_ExceptionFieldName='EquipmentNumber'
			return -1
		end
 

 	if not exists(select EquipmentId from Equipment
		 where EquipmentId = @I_PKId)
	BEGIN
	        INSERT INTO dbo.Equipment (
			EquipmentId ,EquipmentNOId ,EquipmentNumber ,FixedAssetNumber ,WorkshopId ,EquipmentLocation ,PurchaseDate ,WarrantyEndDate ,
			BuyPrice ,ResponsibilityUser ,InstallDate ,EquipmentPictrue,Vendor,CreateType ,ManufacturingNumber,
			PrenetSalvage,ExpectedTotalProduction,ProductionThismonth,ExpectedServiceLife,EquipmentStatusId ) VALUES(
			@I_PKId,@EquipmentNOId,@EquipmentNumber,@FixedAssetNumber,@workshopid,@EquipmentLocation,@PurchaseDate,@WarrantyEndDate,
			@BuyPrice,@ResponsibilityUser,@InstallDate,@EquipmentPictrue,@Vendor,'1',@ManufacturingNumber,@PrenetSalvage,
			@ExpectedTotalProduction,@ProductionThismonth,@ExpectedServiceLife,'URC1000000EQ')
			IF @EquipmentCfg>''
			begin
			--更新设备配置
			BEGIN TRAN
       update Product SET  product.ProductDescription_2 =@EquipmentCfg
	   WHERE ProductId =@EquipmentNOId			
            COMMIT tran
		    END
            IF @manufacturerInfor>''
			begin
			--更新设备制造商
			BEGIN TRAN
       update Product SET  product.manufacturerInfor =@manufacturerInfor
	   WHERE ProductId =@EquipmentNOId			
            COMMIT tran
		    end
	set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
	END
    ELSE
    begin



		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
	    

		--更新
		    
			update Equipment set
				EquipmentNumber=@EquipmentNumber,
				EquipmentTypeId=@EquipmentTypeId,
				EquipmentStatusId=@EquipmentStatusId,
                ResponsibilityUser=@ResponsibilityUser,
                Note=@Note,
				EquipmentPictrue=@EquipmentPictrue,
				FixedAssetNumber=@FixedAssetNumber,
				WorkshopId=@WorkshopId,
				EquipmentLocation=@EquipmentLocation,
				PurchaseDate=@PurchaseDate,
				WarrantyEndDate=@WarrantyEndDate,
				InstallDate=@InstallDate,
				Vendor=@Vendor,
				ManufacturingNumber=@ManufacturingNumber,
				PrenetSalvage=@PrenetSalvage,
				ExpectedTotalProduction=@ExpectedTotalProduction,
				ProductionThismonth=@ProductionThismonth,
				ExpectedServiceLife=@ExpectedServiceLife
				where
				EquipmentId = @I_PKId 

				  ---读出原来的制造商信息
		  DECLARE @readM NVARCHAR(100),@peizi NVARCHAR( 100)
		     IF @manufacturerInfor >''
			  BEGIN
		    SELECT @readM=manufacturerInfor FROM dbo.Product WHERE ProductId =@EquipmentNOId 
                IF @readM<>@manufacturerInfor
				 BEGIN
				 	BEGIN TRAN
				   update Product SET  product.manufacturerInfor =@manufacturerInfor
				   WHERE ProductId =@EquipmentNOId
     
			
                COMMIT TRAN 
                 END                 
			 END
               IF @peizi >''
			  BEGIN
		    SELECT @peizi=ProductDescription_2  FROM dbo.Product WHERE ProductId =@EquipmentNOId 
                IF @peizi<>@EquipmentCfg
				 BEGIN
				 	BEGIN TRAN
				   update Product SET  product.ProductDescription_2  =@peizi
				   WHERE ProductId =@EquipmentNOId
     
			
                COMMIT TRAN 
                 END                 
			 end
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

