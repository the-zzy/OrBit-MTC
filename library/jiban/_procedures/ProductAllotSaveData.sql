
-- =============================================
-- Author:		<neil>
-- Create date: <04  5 2012  1:57PM>
-- Description:	为ProductAllot创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductAllotSaveData]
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
@ProductAllotName  nvarchar(50)='',
@ProductAllotDescription  nvarchar(100)='',
@ProductAllotType nvarchar(50)='',
@ProductAllotTypeName nvarchar(200)='',
@FromWareHouseId  char(12)='',
@FromWareHouseName nvarchar(50) = '',
@ToWareHouseId  char(12)='',
@ToWareHouseName nvarchar(50) = ''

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

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	declare @ToDivisionId char(12)
	declare @ToVendorId char(12)
	SELECT @ToDivisionId=Divisionid,@ToVendorId=VendorId FROM Workcenter where WorkcenterId=@ToWareHouseId


	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='ProductAllot'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--if @FromWareHouseId=@ToWareHouseId
	--begin
	--	set @I_ReturnMessage='ServerMessage:调出仓库不能和调入仓库相同!'
	--	return -1
	--end

	declare @BillStates varchar(20)=''

	if IsNull(@ProductAllotName,'')=''
		exec TxnBase_BillNewSN
		    @BillId = '' ,                     -- char(12)
		    @BillName = N'ProductAllot' ,                  -- nvarchar(100)
		    @BillStates = @BillStates OUTPUT , -- varchar(20)
		    @SNHead = N'' ,                    -- nvarchar(50)
		    @SNLen = 0 ,                       -- int
		    @NewSN = @ProductAllotName OUTPUT            -- varchar(30)
		

	
    if not exists(SELECT ProductAllotId FROM ProductAllot WHERE ProductAllotId=@I_PKId)
	begin
		
		DECLARE	@NewSN nvarchar(30) 
		set @NewSN=''
		
        EXEC [dbo].[Txnbase_BillNewSN]
		@BillName = N'ProductAllot',
		@NewSN = @NewSN OUTPUT
		if ltrim(@NewSN)=''
		begin
			set @I_ReturnMessage='No ProductAllot SN'
			return -1
		end
		
		Insert into ProductAllot(
				 ProductAllotId,
				 ProductAllotName,
				 ProductAllotDescription,
				 ProductAllotType,
				 FactoryId,
				 DivisionId,
				 WorkcenterId,
				 ToDivisionId,
				 ToVendorId,
				 ToWorkcenterId,
				 ProductAllotStatus,
				 CreateUser
      )Values(
				 @I_PKId,
				 @NewSN,
				 @ProductAllotDescription,
				 @ProductAllotType,
				 @FactoryId,
				 @DivisionId,
				 @FromWareHouseId,
				 @ToDivisionId,
				 @ToVendorId,
				 @ToWareHouseId,
				 '10',
				 @I_OrBitUserName)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

			Update
				ProductAllot
			set
				ProductAllotName = @ProductAllotName ,
				ProductAllotDescription = @ProductAllotDescription ,
				ProductAllotType = @ProductAllotType ,
				WorkcenterId=@FromWareHouseId,
				ToDivisionId=@ToDivisionId,
				ToVendorId=@ToVendorId,
				ToWorkcenterId = @ToWareHouseId 
			WHERE
				ProductAllotId = @I_PKId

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

