
-- =============================================
-- Author:		<administrator>
-- Create date: <11 25 2015  9:25AM>
-- Description:	为REGEquipment创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[REGEquipmentSaveData]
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
@REGEquipmentNO  nvarchar(20)='',
@EquipmentName  nvarchar(20)='',
@AssetNumber  nvarchar(20)='',
@UseDepartmentId  char(12)='',
@UseDepartment NVARCHAR( 20)='',
@PurchasePrice  decimal(18,2)=0,	 
@AcceptanceListId  char(12)='',
@InstallationLocation  nvarchar(100)='',
@Remark  nvarchar(200)='',
@AcceptanceListNO1 NVARCHAR( 20)='',
@EquipmentTypeNO NVARCHAR( 20)='',
@PurchaseDate DATETIME =NULL,
@EquipmentVendor NVARCHAR( 200)='',
@WarrantyEndDate DATETIME =NULL,
@EquipmentNO NVARCHAR( 20)='',
@EquipmentNOId CHAR (12)='',
@ManufacturingNumber NVARCHAR( 30)=''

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
	set @ModifyObject='REGEquipment'   --这里必须要是当前操作的表名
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
	DECLARE @ReadAcceptanceListId CHAR (12)
	---检查资产号是否有重复
	IF EXISTS (SELECT * FROM dbo.Equipment WHERE FixedAssetNumber = @AssetNumber)
	 BEGIN
	    DECLARE @equipemtnno NVARCHAR( 20),@ReadREGEquipmentId CHAR(12)
		SELECT @equipemtnno=EquipmentNumber,@ReadREGEquipmentId=REGEquipmentId 
		FROM dbo.Equipment WHERE FixedAssetNumber =@AssetNumber
		 IF @equipemtnno IS NULL SET @equipemtnno=''
		 IF @ReadREGEquipmentId <>@I_PKId 
		  begin
	   set @I_ReturnMessage='ServerMessage:资产编号已经被设备号['+@equipemtnno+']占用!'
	   RETURN -1
	       end
     END
     ----检查验收单据
	   IF EXISTS (SELECT *  FROM REGEquipment WHERE AcceptanceListId=@AcceptanceListId AND REGEquipmentId<>@I_PKId )
	    BEGIN
		
		set @I_ReturnMessage='ServerMessage:验收单已经被使用，不能重复!' 
		SET @I_ExceptionFieldName='AcceptanceListNO1'
		SELECT @ReadAcceptanceListId=AcceptanceListId  FROM dbo.REGEquipment WHERE REGEquipmentId =@I_PKId 
		BEGIN TRAN
        UPDATE AcceptanceList SET   yanshouFinish='1' WHERE AcceptanceListId=@ReadAcceptanceListId
        COMMIT tran
	   RETURN -1
	        
        END   
		 ---得到安装时间
			DECLARE @installdate DATETIME
            SELECT @installdate=InstallationDate  FROM dbo.AcceptanceList where AcceptanceListId= @AcceptanceListId     
    if not exists(SELECT REGEquipmentId FROM REGEquipment WHERE REGEquipmentId=@I_PKId)
		BEGIN
		 DECLARE @SN NVARCHAR( 20)
          EXEC CreateZCDengJiSN @SN OUTPUT
		Insert into REGEquipment(
				 REGEquipmentId,
				 REGEquipmentNO,
				 EquipmentNOId,
				 AssetNumber,
				 UseDepartment,
				 PurchasePrice,
				 AcceptanceListId,
				 InstallationLocation,
				 Remark,
				 PurchaseDate,
				 EquipmentVendor,
				 WarrantyEndDate,
				 ManufacturingNumber
      )Values(
				 @I_PKId,
				 @SN,
				 @EquipmentNOId,
				 @AssetNumber,
				 @UseDepartmentId,
				 @PurchasePrice,
				 @AcceptanceListId,
				 @InstallationLocation,
				 @Remark,
				 @PurchaseDate,
				 @EquipmentVendor,
				 @WarrantyEndDate,
				 @ManufacturingNumber)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged OUTPUT
           
			--- 插入设备表中
			DECLARE @equipmentid CHAR( 12)
			EXEC dbo.SysGetObjectPKId '','equipment',@equipmentid OUTPUT
             INSERT INTO dbo.Equipment (EquipmentId,EquipmentnoId,FixedAssetNumber ,REGEquipmentId,dbo.WorkshopId,equipmentlocation,purchasedate,vendor,buyprice,
			 WarrantyEndDate,installdate,ManufacturingNumber,EquipmentStatusId)
			 VALUES (@equipmentid,@EquipmentnoId,@AssetNumber,@I_PKId,@UseDepartmentId,@InstallationLocation,@PurchaseDate,@EquipmentVendor,@PurchasePrice,
			 @WarrantyEndDate,@installdate,@ManufacturingNumber,'URC1000000EQ')
			
		end
        else
		BEGIN
         DECLARE @isfinish BIT
		 SET @isfinish=0
         SELECT @isfinish=isFinish  FROM REGEquipment WHERE REGEquipmentId =@I_PKId 
		 IF @isfinish='1'
		  BEGIN
		  SET @I_ReturnMessage='ServerMessage:不可修改,状态已完成!'
		  RETURN -1
          END    
		           
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
			    BEGIN tran
				Update REGEquipment set 
			    AssetNumber=@AssetNumber,
			    UseDepartment=@UseDepartmentId,
			    PurchasePrice=@PurchasePrice,
			    AcceptanceListId=@AcceptanceListId,
			    InstallationLocation=@InstallationLocation,
			    Remark=@Remark,
				PurchaseDate=@PurchaseDate,
				EquipmentVendor=@EquipmentVendor,
				WarrantyEndDate=@WarrantyEndDate,
				ManufacturingNumber=@ManufacturingNumber WHERE REGEquipmentId=@I_PKId
				 COMMIT tran
			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT
			 
			    BEGIN TRAN
				 UPDATE dbo.Equipment SET 
				FixedAssetNumber=@AssetNumber,
				WorkshopId=@UseDepartmentId,
				equipmentlocation=@InstallationLocation,
				purchasedate=@PurchaseDate,
				vendor=@EquipmentVendor,
				buyprice=@PurchasePrice,
				WarrantyEndDate=@WarrantyEndDate,
				installdate=@installdate,
				ManufacturingNumber=@ManufacturingNumber
				WHERE REGEquipmentId =@I_PKId
                COMMIT TRAN
                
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