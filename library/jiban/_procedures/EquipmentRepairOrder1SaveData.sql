
-- =============================================
-- Author:		<administrator>
-- Create date: <05 11 2010 10:51AM>
-- Description:	为EquipmentRepairOrder创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentRepairOrder1SaveData]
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
@RepairOrderName nvarchar(50)='',
@RepairOrderStatusId char(12)='',
@RepairOrderStatus nvarchar(50)='',
@RegistrationDate datetime=null,
@EquipmentId char(12)='',
@FixedAssetNumber nvarchar(50)='',
@EquipmentNumber nvarchar(50)='',
@EquipmentSpecification nvarchar(100)='',
@EquipmentType nvarchar(50)='',
@BelongtoDivision nvarchar(50)='',
@EquipmentLocation nvarchar(100)='',
@PurchaseDate datetime=null,
@WarrantyEndDate datetime=null,
@Vendor nvarchar(50)='',
 
 
@RepairLevelId char(12)='',
@RepairLevel nvarchar(50)='',
@Repairer nvarchar(200)='',
@FailureDescription nvarchar(200)='',
 
@FailureAnalysis nvarchar(200)='',
@RepairMethod nvarchar(200)='',
@ReplaceParts nvarchar(200)='',
@UpkeepCost float=0,
@RepairLocation nvarchar(50)='',
@RepairOKDate datetime=NULL,
@FailureTypeId CHAR(12)='',
@FailureType NVARCHAR( 10)='',
@MachineRepair NVARCHAR( 20),
@MachineRepairId CHAR(12)='',
@RepairMark NVARCHAR( 200)=''
 


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
--set @I_ReturnMessage=@RepairOrderStatusId
--return -1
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
	set @ModifyObject='EquipmentRepairOrder'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end
	--各种规则检查段开始
	--判断是否有命名冲突
	DECLARE @CreateUser NVARCHAR( 30)
	SELECT @CreateUser=UserDescription  FROM dbo.SysUser WHERE UserId =@I_OrBitUserId 
	if exists(select EquipmentRepairOrderId from EquipmentRepairOrder 
		where RepairOrderName=@RepairOrderName and EquipmentRepairOrderId != @I_PKId)		
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='EquipmentRepairOrder'
			return -1
		end

--判断是否是新增的记录
	if not exists(select EquipmentRepairOrderId from EquipmentRepairOrder
		 where EquipmentRepairOrderId = @I_PKId)
	begin		
	  DECLARE @sn NVARCHAR( 20)
	  EXEC CreateWeiXiuSN @sn OUTPUT 

		--新增
		--执行主表的Insert
		Insert into EquipmentRepairOrder(
				EquipmentRepairOrderId,
				RepairOrderName,
				RegistrationDate,
				EquipmentId,
				CreateUser,
				FailureDescription,
				FailureTypeId
				) 
				values(
				@I_PKId,
				@sn,
 
				GETDATE(),
				@EquipmentId,
				@CreateUser,
				@FailureDescription,
				@FailureTypeId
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
	

		--更新
		      DECLARE @workflowstepid CHAR(12)
			  SELECT @workflowstepid=workflowstepid  FROM EquipmentRepairOrder WHERE EquipmentRepairOrderId=@I_PKId 
			  ---如果是第一站
			    IF UPPER(@workflowstepid)='WFS10000010C'
				BEGIN
                 BEGIN tran
			update EquipmentRepairOrder set
 
				Repairer=@Repairer,
				FailureDescription=@FailureDescription,
				FailureTypeId=@FailureTypeId
				where
				EquipmentRepairOrderId = @I_PKId 
				COMMIT TRAN
				end
				
				----如果是在受理处
                   IF UPPER(@workflowstepid)='WFS10000010D'
				BEGIN
				 DECLARE @Acceptance BIT
                 SET @Acceptance=0
				  SELECT @Acceptance=Acceptance FROM EquipmentRepairOrder WHERE EquipmentRepairOrderid=@i_pkid
				   IF @Acceptance=0
				    BEGIN
					 set @I_ReturnMessage='ServerMessage:请先对该单据进行受理!'
					 RETURN -1
                    end
                 BEGIN tran
			   update EquipmentRepairOrder set
				Repairer=@Repairer,---维修人员
               FailureAnalysis=@FailureAnalysis , ---维修分析
			   RepairMethod=@RepairMethod ,
			   FinishDate=GETDATE() ,
			   Receipt='1'  ---需回执
			WHERE
				EquipmentRepairOrderId = @I_PKId 
				COMMIT TRAN 
				end
				
					----如果是在回执处
                   IF UPPER(@workflowstepid)='WFS10000010E'
				BEGIN
                 BEGIN tran
			   update EquipmentRepairOrder set
				MachineRepair=@MachineRepairId,---设备是否修好
               RepairMark=@RepairMark,  ---回执补充信息
			   ReceiptUser=@CreateUser,
			   TimeOfReceiptDate=GETDATE(),
			   Receipt='2' --- 已回执
			   	WHERE
				EquipmentRepairOrderId = @I_PKId 
				COMMIT TRAN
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
