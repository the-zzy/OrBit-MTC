 
CREATE PROCEDURE [dbo].[GageCheckInSaveData]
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
@GageCheckId  char(12)='',----
@GageTableId  char(12)='',---
@GageCode  nvarchar(50)='',---
@GageType  nvarchar(50)='',----
@GageTypeId CHAR(12)='',----
@GageName  nvarchar(50)='',---
@Maker  nvarchar(255)='',---
@ABCtype  nvarchar(10)='',----
@GageStatus  nvarchar(50)='',
@AssetsType  nvarchar(50)='',---
@BuyDate  datetime=null,---
@Price  float=0,---
@Unit  CHAR (12)='',
@Remark  nvarchar(255)='',----
@typecode nvarchar(20)='',
@AssetsNum nvarchar(50)='',---
@LeaFaNum NVARCHAR( 30)='',---
@GageModel NVARCHAR( 30)='',---
@GageSerialNM NVARCHAR( 20)='',
@LibraryLocation NVARCHAR( 20)='',
@LibraryLocationId CHAR( 12)='',
@LeadingPerson NVARCHAR( 20)=''
 

--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData
	
	SET @typecode=LTRIM(RTRIM(@typecode))
	SET @GageCode=@typecode+@GageSerialNM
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
	set @ModifyObject='GageCheckIn'   --这里必须要是当前操作的表名
	set @ModifyType =''
	DECLARE @workcenterid CHAR( 12)
	SELECT @workcenterid=workcenterId  FROM GageCheck WHERE GageCheckId=@I_ParentPKId 
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END
    IF EXISTS (SELECT * FROM GageCheckIn WHERE GageCode =@GageCode AND GageCheckInId!=@I_PKId AND IsDelete ='0')
	 BEGIN
	   set @I_ReturnMessage='ServerMessage:该序号已经被使用过!'
		return -1
     END
    
    if not exists(SELECT GageCheckInId FROM GageCheckIn WHERE GageCheckInId=@I_PKId)
		begin

		-------------生成金越内部量具编号
		--  DECLARE @ReSer NVARCHAR( 30)
		--EXEC GetGageSN @type,@ReSer OUTPUT
		 
	--		SET @I_ReturnMessage='DEBUG:DD' 
	--RETURN -1
		--------------------------------

		 IF EXISTS (SELECT * FROM dbo.Equipment WHERE Equipment.EquipmentNumber =@GageCode AND IsAvalid =1)
	 BEGIN
	    set @I_ReturnMessage='ServerMessage:该具体编号已经被占用!'
		return -1
     end
		Insert into GageCheckIn(
				 GageCheckInId,
				 GageCheckId,
				 GageCode,
				 GageTypeId,
				 LeaFaNum,
				 Maker,
				 ABCtype,
				 AssetsType,
				 BuyDate,
				 Price,
				 Remark,
				 CreateDate,
				 AssetsNum,
				 GageSerialNM,
				 workscenterid
 

      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @GageCode,
				  @GageTypeId,
				 @LeaFaNum,
				 @Maker,
				 @ABCtype,
                 @AssetsType,
                 @BuyDate,
                 @Price,
				  @Remark,
				 getdate(),
				 @AssetsNum ,
				 @GageSerialNM,
				 @workcenterid
				 )

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
			---向设备表中插数量
			  DECLARE @equipmentid CHAR( 12)
			  EXEC dbo.SysGetObjectPKId  '','equipment',@equipmentid OUTPUT
             INSERT INTO dbo.Equipment (EquipmentId ,EquipmentNOId,equipmentnumber,FixedAssetNumber ,PurchaseDate ,BuyPrice ,ManufacturingNumber,gagestatusid,workcenterid,
			 Maker,ABCtype,AssetsType,GageSerialNM)
			 VALUES ( @equipmentid,@GageTypeId,@GageCode,@AssetsNum,@BuyDate,@Price,@LeaFaNum,'URC1000000MY',@workcenterid,
			 @Maker ,@ABCtype ,@AssetsType ,@GageSerialNM )
		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
 

				Update GageCheckIn set 
			    LeaFaNum=@LeaFaNum,
			    Maker=@Maker,
			    ABCtype=@ABCtype,
			    AssetsType=@AssetsType,
			    BuyDate=@BuyDate,
			    Price=@Price,
			    Remark=@Remark,
				AssetsNum=@AssetsNum
				WHERE GageCheckInId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT
			   BEGIN TRAN
			   UPDATE dbo.Equipment SET FixedAssetNumber=@AssetsNum,Maker=@Maker,ABCtype=@ABCtype,AssetsType=@AssetsType,
			   BuyPrice =@Price,Equipment.PurchaseDate=@BuyDate
			   WHERE EquipmentNumber =@GageCode AND IsAvalid ='1'
               COMMIT tran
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





