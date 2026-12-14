 
CREATE PROCEDURE [dbo].[GageAssetRegisterSaveData]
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
@AssetRegisterSN  nvarchar(30)='',
@AssetNumber  nvarchar(30)='',
@ProductId  char(12)='',
@GageSerialNM  nvarchar(20)='',
@GageNumber NVARCHAR( 20)='',
@WorkCenterId  char(12)='',
@userworkCenter NVARCHAR( 20)='',
@BuyPirce FLOAT =0,
@BuyDate DATETIME  =NULL,
@GageCodeNO NVARCHAR(20)='',
@GageName NVARCHAR( 20)='',
@GageSpc NVARCHAR( 20)='',
@AssetsType NVARCHAR(20)='',
@ABCtype NVARCHAR( 20)='',
@MarkNumber NVARCHAR( 20)='',
@Maker NVARCHAR( 100)=''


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
	set @ModifyObject='AssetRegister'   --这里必须要是当前操作的表名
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
	DECLARE @mix NVARCHAR(30)
	SET @mix=@GageCodeNO+@GageSerialNM
	  DECLARE @isfinish BIT
        SELECT @isfinish=isfinish FROM dbo.AssetRegister WHERE AssetRegisterId =@I_PKId 
		  IF @isfinish='1'
		  BEGIN
		  	set @I_ReturnMessage='ServerMessage:该登记卡已完成,不能做修改!'
			 
			return -1
          END
          IF @AssetsType='固定资产'
		  BEGIN
		  IF @AssetNumber='' OR @AssetNumber IS NULL
		  BEGIN
		  set @I_ReturnMessage='ServerMessage:请填写资产编号'
			 
			return -1
		  END
		  END
	DECLARE @equipmentid CHAR( 12)
    if not exists(SELECT AssetRegisterId FROM AssetRegister WHERE AssetRegisterId=@I_PKId)
		BEGIN
		DECLARE @SN NVARCHAR( 20)
		IF EXISTS (SELECT * FROM dbo.Equipment WHERE EquipmentNumber =@mix)
		BEGIN
					set @I_ReturnMessage='ServerMessage:编号已经被使用!'
			set @I_ExceptionFieldName='GageSerialNM'
			return -1
        end
		IF @AssetNumber>''
		BEGIN
			IF EXISTS (SELECT * FROM dbo.Equipment WHERE FixedAssetNumber =@AssetNumber)
		BEGIN
					set @I_ReturnMessage='ServerMessage:资产编号已经被使用!'
			set @I_ExceptionFieldName='AssetNumber'
			return -1
        END
		END
      
        EXEC CreateAssetRegisterSN @SN OUTPUT

		Insert into AssetRegister(
				 AssetRegisterSN,
				 AssetNumber,
				 ProductId,
				 EquipmentNO,
				 WorkCenterId,
				 AssetRegisterId,
				 AssetType,
				 BuyPirce,
				 BuyDate,
				 iseq,
				 ABCtype,
				 MarkNumber,
				 Maker,
				 GageSerialNM
      )Values(
				 @SN,
				 @AssetNumber,
				 @ProductId,
				 @mix,
				 @WorkcenterId,
				 @I_PKId,
				 @AssetsType,
				 @BuyPirce,
				 @BuyDate,
				 '0',
				 @ABCtype,
				 @MarkNumber,
				 @Maker,
				 @GageSerialNM)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
			
			EXEC dbo.SysGetObjectPKId  '','Equipment',@equipmentid OUTPUT
            INSERT INTO dbo.Equipment (EquipmentId ,EquipmentNOId,equipmentnumber,FixedAssetNumber ,GageStatusId,
			WorkCenterId,PurchaseDate,BuyPrice  ,GageSerialNM,Maker,ManufacturingNumber)VALUES
            (@equipmentid,@ProductId ,@mix ,@AssetNumber ,'URC1000000MY',@WorkCenterId  ,@BuyDate ,@BuyPirce ,
		  @GageSerialNM,@Maker ,@MarkNumber)
			
	      END
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update AssetRegister set 
			    WorkCenterId=@workcenterId,
				BuyPirce=@BuyPirce,
				BuyDate=@BuyDate ,
				ABCtype=@ABCtype,
				MarkNumber=@MarkNumber,
				Maker=@Maker
 WHERE AssetRegisterId=@I_PKId
                  SELECT @equipmentid =EquipmentId  FROM dbo.Equipment WHERE EquipmentNumber  =@mix 
                   BEGIN TRAN
				   UPDATE dbo.Equipment SET WorkcenterId =@workcenterid ,			 
				   BuyPrice =@BuyPirce ,PurchaseDate =@BuyDate ,
				   ABCtype=@ABCtype,
				   Maker=@Maker,
				   ManufacturingNumber=@MarkNumber
				    WHERE  EquipmentId =@equipmentid 
                   COMMIT tran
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