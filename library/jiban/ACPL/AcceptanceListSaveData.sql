
-- =============================================
-- Author:		<administrator>
-- Create date: <11 24 2015  8:56AM>
-- Description:	为AcceptanceList创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AcceptanceListSaveData]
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
@AcceptanceListNO  nvarchar(20)='',
@PurchaseOrderId  char(12)='',
@EquipmentName  nvarchar(20)='',
@EquipmentTypeNO  nvarchar(20)='',
@InstallationLocation  nvarchar(200)='',
@InstallationDate  datetime=null,
@Recipient  nvarchar(30)='',
@ContactPhone  nvarchar(20)='',
@Situation1  nvarchar(2)='',
@Situation2  nvarchar(2)='',
@Situation3  nvarchar(2)='',
@Situation4  nvarchar(2)='',
@Orther  nvarchar(200)='',
@PurchaseOrderNO1  NVARCHAR(20)='',
@yangshouFile NVARCHAR(20)='',
@AcceptanceEquipentId CHAR(12)='',
@EquipmentNO NVARCHAR( 20)='',
@ManufacturingNumber NVARCHAR( 30)='',
@YanHuoDanId CHAR( 12)='',
@YanHuoDan NVARCHAR( 20)=''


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
	set @ModifyObject='AcceptanceList'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	 if exists(select AcceptanceListId from AcceptanceList 
		where ManufacturingNumber=@ManufacturingNumber AND PurchaseOrderId=@PurchaseOrderId AND AcceptanceListId=@I_PKId  )		
		begin
			set @I_ReturnMessage='ServerMessage:出厂编号有重复'
			set @I_ExceptionFieldName='ManufacturingNumber'
			return -1
		end


	---读出引用的采购单的数量
	DECLARE @sumqty INT ,@ReadQty INT 
               
    if not exists(SELECT AcceptanceListId FROM AcceptanceList WHERE AcceptanceListId=@I_PKId)
		BEGIN
		      
 SELECT @sumqty=PurchaseOrderDetail.PurchaseQty FROM dbo.PurchaseOrderDetail WHERE PurchaseOrderId =@PurchaseOrderId AND PurchaseOrderDetail.PurchaseProduct =@AcceptanceEquipentId
	 --读出验收单在同一个采购单同一个设备的数量
SELECT  @ReadQty=COUNT( AcceptanceList.AcceptanceListId) 
FROM      AcceptanceList INNER JOIN
                PurchaseOrderDetail ON AcceptanceList.PurchaseOrderId = PurchaseOrderDetail.PurchaseOrderId AND 
                AcceptanceList.AcceptanceEquipentId = PurchaseOrderDetail.PurchaseProduct
				WHERE AcceptanceList.PurchaseOrderId =@PurchaseOrderId AND AcceptanceList.AcceptanceEquipentId=@AcceptanceEquipentId 
				IF @ReadQty IS NULL SET @ReadQty =0
				IF @sumqty IS NULL SET @sumqty=0
				 IF @ReadQty>=@sumqty
				  BEGIN
			 	set @I_ReturnMessage='ServerMessage:采购单的数量已达到验收设备的数量，不能再次引用!'
			 
			return -1
                  END   
        DECLARE @SN NVARCHAR(20)
		EXEC CreateYanShouSN @SN OUTPUT
		Insert into AcceptanceList(
				 AcceptanceListId,
				 AcceptanceListNO,
				 PurchaseOrderId,
				 AcceptanceEquipentId,
 
				 InstallationLocation,
				 InstallationDate,
				 Recipient,
				 ContactPhone,
				 Situation1,
				 Situation2,
				 Situation3,
				 Situation4,
				 Orther,
				 yangshouFile,
				 ManufacturingNumber,
				 YanHuoDanId
      )Values(
				 @I_PKId,
				 @SN,
				 @PurchaseOrderId,
				 @AcceptanceEquipentId,
				 @InstallationLocation,
				 @InstallationDate,
				 @Recipient,
				 @ContactPhone,
				 @Situation1,
				 @Situation2,
				 @Situation3,
				 @Situation4,
				 @Orther,
				 @yangshouFile,
				 @ManufacturingNumber,
				 @YanHuoDanId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		BEGIN
          ---
		  DECLARE @status BIT
          SET @status =0
		    SELECT @status=isclose FROM AcceptanceList WHERE AcceptanceListID=@I_PKId 
			IF @status='1'
			 BEGIN
			  SET @I_ReturnMessage='ServerMessage:单据已关闭不能修改!'
			  RETURN -1
             end
 SELECT @sumqty=PurchaseOrderDetail.PurchaseQty FROM dbo.PurchaseOrderDetail WHERE PurchaseOrderId =@PurchaseOrderId AND PurchaseOrderDetail.PurchaseProduct =@AcceptanceEquipentId
	 --读出验收单在同一个采购单同一个设备的数量
SELECT  @ReadQty=COUNT( AcceptanceList.AcceptanceListId) 
FROM      AcceptanceList INNER JOIN
                PurchaseOrderDetail ON AcceptanceList.PurchaseOrderId = PurchaseOrderDetail.PurchaseOrderId AND 
                AcceptanceList.AcceptanceEquipentId = PurchaseOrderDetail.PurchaseProduct
				WHERE AcceptanceList.PurchaseOrderId =@PurchaseOrderId AND AcceptanceList.AcceptanceEquipentId=@AcceptanceEquipentId AND
                AcceptanceList.AcceptanceListId !=@i_pkid
				IF @ReadQty IS NULL SET @ReadQty =0
				IF @sumqty IS NULL SET @sumqty=0
				 IF @ReadQty>=@sumqty
				  BEGIN
			 	set @I_ReturnMessage='ServerMessage:采购单的数量已达到验收设备的数量，不能再次引用!'
			 
			return -1
                  END   
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update AcceptanceList set 
			    PurchaseOrderId=@PurchaseOrderId,
			    AcceptanceEquipentId=@AcceptanceEquipentId,
			    InstallationLocation=@InstallationLocation,
			    InstallationDate=@InstallationDate,
			    Recipient=@Recipient,
			    ContactPhone=@ContactPhone,
			    Situation1=@Situation1,
			    Situation2=@Situation2,
			    Situation3=@Situation3,
			    Situation4=@Situation4,
			    Orther=@Orther,
				yangshouFile=@yangshouFile,
				ManufacturingNumber=@ManufacturingNumber,
				YanHuoDanId=@YanHuoDanId WHERE AcceptanceListId=@I_PKId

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