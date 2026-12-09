
-- =============================================
-- Author:		<andraw>
-- Create date: <09 23 2016 10:37AM>
-- Description:	为CommodityInspectionItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CommodityInspectionItemSaveData]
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
@CommodityInspectionId  char(12)='',
@CommodityInspectionItemId VARCHAR(12)='',
@SerialNumber  nvarchar(50)='',
@Models  nvarchar(50)='',
@IsOriginal  bit =0,
@BatchNumber VARCHAR(20)='',
@IdentifyTheSingle  nvarchar(100)='',
@SwingingBase NVARCHAR(40)='',
@RemoteControl NVARCHAR(40)='',
@devision  nvarchar(50)='',
@scraptype  nvarchar(40)='',
@Scrapzoone NVARCHAR(40)='',
@attechment  nvarchar(100)='',
@InstructionBook NVARCHAR(10)='',
@pol         NVARCHAR(50)='',
@backshellng NVARCHAR(100)='',
@backboardng NVARCHAR(50)='',
@preboxng    NVARCHAR(50)='',
@servicesweb NVARCHAR(50)='',
@AppearanceProblem NVARCHAR(50)='',
@DepartName  NVARCHAR(100)='',
@Remarks  nvarchar(200)='',
@PersonNumber VARCHAR(50)=''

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
	declare @tmpSerialNumber nvarchar(50)
	declare @Process  nvarchar(100)

	set @Process=''
	set @tmpSerialNumber=''
	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='CommodityInspectionItem'   --这里必须要是当前操作的表名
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

    if not exists(SELECT CommodityInspectionItemId FROM CommodityInspectionItem WHERE CommodityInspectionItemId=@I_PKId)
		begin
		if exists(select 1 from CommodityInspectionItem where SerialNumber=@SerialNumber)
		begin
			set @I_ReturnMessage='ERROR：您输入的SN号已经存在！'
			return -1
		end
		Insert into CommodityInspectionItem(
				 CommodityInspectionItemId,
				 CommodityInspectionId,
				 Models,
				 SerialNumber,
				 IdentifyTheSingle,
				 AppearanceProblem,
				 SwingingBase,
				 RemoteControl,
				 InstructionBook,
				 Remarks,
				 CommodityInspectionPerson,
				 BatchNumber,				
				 IsOriginal,
				 UserId,
				 CommodityInspectionDate,
				 Devision,
				 DepartName,Attechment,pol,BackShellng,BackBoardng,PreBoxng,ServicesWeb
      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @Models,
				 @SerialNumber,
				 @IdentifyTheSingle,
				 @AppearanceProblem,
				 @SwingingBase,
				 @RemoteControl,
				 @InstructionBook,
				 @Remarks,
			     @PersonNumber,
				 @BatchNumber,				
				 @IsOriginal,
				 @I_OrBitUserId,
				 CONVERT(CHAR,GETDATE(),23),
				 @Devision,
				 @DepartName,@Attechment,@pol,@BackShellng,@BackBoardng,@PreBoxng,@ServicesWeb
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
				
				---检查该SN号码是否已经做了包装，如果已做则不可以修改
				if ISNULL(@I_PKid,'')=''
				begin
					set @I_ReturnMessage='未获取到有效的个改对象!'
					return -1
				end 
				select top 1 @tmpSerialNumber=SerialNumber from CommodityInspectionItem where CommodityInspectionItemId=@I_PKid
				if ISNULL(@tmpSerialNumber,'')=''
				begin
					set @I_ReturnMessage='你所选择行没有整机条码,请检查!'
					return -1
				end
				select @Process from CommodityInspectionWIP where SerialNumber=@tmpSerialNumber
				if isnull(@Process,'')='包装'
				begin
					set @I_ReturnMessage='你所选机器[ '+@tmpSerialNumber+' ]已经包装，不允许修改客户!'
					return -1
				end
				if isnull(@Process,'')='完成'
				begin
					set @I_ReturnMessage='你所选机器[ '+@tmpSerialNumber+' ]已经商检完成，不允许修改客户!'
					return -1
				end

				Update CommodityInspectionItem set 
			     Models=@models,
				 SerialNumber =@SerialNumber,
				 IdentifyTheSingle=@IdentifyTheSingle,
				 AppearanceProblem=@AppearanceProblem,
				 SwingingBase=@SwingingBase,
				 RemoteControl=@RemoteControl,
				 InstructionBook=@InstructionBook,
				 Remarks=@Remarks,
				 CommodityInspectionPerson = @PersonNumber,
				 BatchNumber=@BatchNumber,				
				 IsOriginal=@IsOriginal,
				 UserId=@I_OrBitUserId,
				 Devision=@devision,
				 DepartName=@DepartName,Attechment=@attechment,pol=@pol,BackShellng=@backshellng,BackBoardng=@backboardng,PreBoxng=@preboxng,ServicesWeb=@servicesweb
			
				WHERE CommodityInspectionItemId=@I_PKId

				--更新工作流表
				if exists(select 1 from CommodityInspectionWIP where SerialNumber=@tmpSerialNumber)    
				   update CommodityInspectionWIP set Models=@Models,SerialNumber=@SerialNumber	 where SerialNumber=@tmpSerialNumber
				--更新维修表
				if exists(select 1 from CommodityInspectionRepair where SerialNumber=@tmpSerialNumber) 
				  update  CommodityInspectionRepair set Models=@Models,SerialNumber=@SerialNumber	 where SerialNumber=@tmpSerialNumber
				--更新测试表
				if exists(select 1 from CommodityInspectionTest where SerialNumber=@tmpSerialNumber) 
				  update CommodityInspectionTest set Models=@Models,SerialNumber=@SerialNumber	 where SerialNumber=@tmpSerialNumber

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