
-- =============================================
-- Author:		<administrator>
-- Create date: <10 27 2014  4:28PM>
-- Description:	为GageLedger创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageLedgerSaveData]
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

@GageTypeId  char(12)='',----  量具代码ID  PRODUCTID
@GageCode  nvarchar(50)='',---量具编号
@GageType  nvarchar(50)='',----量具类型
@GageName  nvarchar(50)='',---量具名称
 
@GageModel  nvarchar(255)='',---量具型号
@LeaFaNum  nvarchar(255)='',----出厂编号
@Maker  nvarchar(255)='',----制造厂商
@ABCtype  nvarchar(10)='',----
@CaliUnit  nvarchar(200)='',---检定单位
 
@UseReq  nvarchar(255)='',---使用要求
@CheckDate  datetime=null,---检定日期
@CheckResults nvarchar(10)='',---检验/校准结果
@CheckCycle  int=0,---检定周期(天)
@EffectiveDate  datetime=null,---量具有效时间至
@GageStatus  nvarchar(50)='',---量具状态
@AssetsType  nvarchar(50)='',---资产类别
@BuyDate  datetime=null,---购买日期
@Price  float=0,----价格
@Unit  char(5)='',---单位
@ScrapReason  nvarchar(255)='',----报废原因
 
@LostReason  nvarchar(255)='',----遗失原因
 
 @LeadingPerson NVARCHAR( 30)='',---量具借用人员
@LentDate datetime=null,----领用日期
@LibraryLocation nvarchar(100)='',----库房
@LibraryLocationId CHAR (12)='',---
 
@AssetsNum nvarchar(50)='',---固定资产编号
@GageMaintenanceReasons nvarchar(200)='',----量具维修原因
@GageDisableReasons nvarchar(200)='',---量具停用原因
@GageStatusId CHAR(12)='',----
@GageSerialNM NVARCHAR(20)='',-----同类序号
@NextSongJianDate DATETIME =NULL, ---下一次检定时间 
@typecode NVARCHAR( 30)='',---量具代码
@GagePrenetSalvage FLOAT  =0 , ---预计净残值(元)
@GageNetSalvageRate NVARCHAR( 20)='',
@GageYearlyDepreciation nvarchar(20)='',
@GageMonthDepreciation NVARCHAR( 20)='',
@GageExpectedServiceLife INT =0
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
    
	DECLARE @mixstr NVARCHAR( 30)
	SET @mixstr=LTRIM(RTRIM(@typecode))  +LTRIM(RTRIM(@GageSerialNM))
	    
		IF EXISTS (SELECT EquipmentId FROM dbo.Equipment WHERE EquipmentNumber =@mixstr AND EquipmentId !=@I_PKId AND IsAvalid ='1' )
		BEGIN
		set @I_ReturnMessage='ServerMessage:该同类次序号存在!'
		SET @I_ExceptionFieldName='GageSerialNM'
		return -1
        END  
		IF @AssetsNum>''
			  BEGIN
			   IF EXISTS (SELECT * FROM dbo.Equipment WHERE FixedAssetNumber =@AssetsNum AND EquipmentId !=@I_PKId AND IsAvalid ='1' )
			   BEGIN
			   set @I_ReturnMessage='ServerMessage:该固定资产号已经被使用!'
			   SET @I_ExceptionFieldName='AssetsNum'
		        return -1
               end
             END     
		if not exists(SELECT EquipmentId FROM Equipment WHERE EquipmentId=@I_PKId)
		BEGIN
		     
			INSERT INTO dbo.Equipment (EquipmentId ,EquipmentNOId ,EquipmentNumber ,GageSerialNM,FixedAssetNumber ,
			workcenterId ,PurchaseDate ,BuyPrice ,CreateType ,PrenetSalvage ,ExpectedServiceLife ,GageStatusId ,Maker ,
			ABCtype ,AssetsType ,UseReq ,CaliUnit ,CheckCycle ,EffectiveDate ,ManufacturingNumber ,NextCheckDate,CheckDate) VALUES 
			(@i_pkid,@GageTypeId,@mixstr ,@GageSerialNM,@AssetsNum ,
			@LibraryLocationId,@BuyDate,@Price,'1',@GagePrenetSalvage,@GageExpectedServiceLife,'URC1000000MY',@Maker ,
			@ABCtype ,@AssetsType,@UseReq ,@CaliUnit ,@CheckCycle ,@EffectiveDate,@LeaFaNum ,DATEADD("DD",@CheckCycle,@CheckDate),@CheckDate)

	     set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged OUTPUT
       
       END
	   ELSE
       begin
	      --获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld OUTPUT
              BEGIN TRAN
			    UPDATE dbo.Equipment
				SET EquipmentNumber =@mixstr ,
				GageSerialNM =@GageSerialNM ,
				FixedAssetNumber =@AssetsNum ,
				workcenterId =@LibraryLocationId ,
				PurchaseDate =@BuyDate ,
				BuyPrice =@Price,
				PrenetSalvage =@GagePrenetSalvage ,
				ExpectedServiceLife =@GageExpectedServiceLife ,
				Maker =@Maker ,
				ABCtype =@ABCtype ,
				UseReq =@UseReq,
				CaliUnit =@CaliUnit,
				CheckCycle =@CheckCycle ,
				EffectiveDate =@EffectiveDate,
				ManufacturingNumber= @LeaFaNum,
				CheckDate=@CheckDate,
				NextCheckDate=DATEADD("DD",@CheckCycle,@CheckDate)
				   WHERE EquipmentId =@I_PKId 
              COMMIT TRAN 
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
				RETURN 0

END



