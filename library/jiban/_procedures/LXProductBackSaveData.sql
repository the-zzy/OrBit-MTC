
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  6 2020  4:04PM>
-- Description:	为LXProductBack创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LXProductBackSaveData]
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
@ProductBackName  nvarchar(50)='',
@ProductBackStatus  nvarchar(50)='',
@ProductBackType  nvarchar(50)='',
@ProductBackDesc  nvarchar(500)='',
@OACreateUserName  nvarchar(50)='',
@OACreateDate  datetime=null,
@GoodOrBadProduct nvarchar(50)='',
@PickingListName nvarchar(50)='',
@FactoryId CHAR(12) = '',
@FactoryName NVARCHAR(50) = ''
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
	declare @NewProductBackName nvarchar(50)
	declare @PickingListType nvarchar(50)
	declare @BillTypeDescription nvarchar(50)
	declare @LXOACreateUserName nvarchar(50)
	declare @BillTypeDes nvarchar(50)
	declare @VendorId char(12)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='LXProductBack'   --这里必须要是当前操作的表名
	set @ModifyType =''
	set @NewProductBackName=''
	set @PickingListType=''
	set @BillTypeDescription=''
	set @LXOACreateUserName=''
	set @BillTypeDes=''
	set @VendorId=''

	declare @DivisionId char(12)=''
	--获取登陆用户的工厂和部门和拉别

	Select @DivisionId=DivisionId from SysUser where UserId=@I_OrBitUserId

	IF NOT EXISTS ( SELECT 1 FROM dbo.Factory WHERE FactoryId = @FactoryId )
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:工厂别不能为空，请选择工厂！'
		RETURN -1;
	END

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end
	if isnull(@FactoryId,'')=''
	begin
	    set @I_ReturnMessage = 'ServerMessage:登陆用户的工厂不能为空!'
	    return -1
	end
	if isnull(@DivisionId,'')=''
	begin
	    set @I_ReturnMessage = 'ServerMessage:登陆用户的部门不能为空!'
	    return -1
	end
	
	select @BillTypeDes=isnull(BillTypeDescription,'') from Bill BI inner join BillType BT on BI.BillId=BT.BillId
    where BI.BillName='LXProductBack' and BillTypeName=@ProductBackType

	if isnull(@PickingListName,'')<>''
	begin
	   select @PickingListType=PickingListType,@DivisionId=ISNULL(ToDivisionId,''),
	   @LXOACreateUserName=OACreateUserName,@FactoryId=FactoryId,
	   @VendorId=ToVendorId
	   from LXPickingList where PickingListName=@PickingListName

	   select @BillTypeDescription=isnull(BillTypeDescription,'') from Bill BI inner join BillType BT on BI.BillId=BT.BillId
       where BI.BillName='LXPickingList' and BillTypeName=@PickingListType
	   
	   if isnull(@BillTypeDescription,'')='Z11'
	   begin
	        if isnull(@BillTypeDes,'')<>'Z12'
			begin
			     set @I_ReturnMessage = 'ServerMessage:发料单移动类型和选择的退料单类型没有绑定关系,请确认是否选错类型!'
	             return -1
			end
	   end
	   else if isnull(@BillTypeDescription,'')='Z41'
	   begin
	        if isnull(@BillTypeDes,'')<>'Z42'
			begin
			     set @I_ReturnMessage = 'ServerMessage:发料单移动类型和选择的退料单类型没有绑定关系,请确认是否选错类型!'
	             return -1
			end
	   end
	   else
	   begin
	         set @I_ReturnMessage = 'ServerMessage:类型出错,请联系管理员!'
	         return -1
	   end

	   if exists(SELECT 1 FROM LXPickingList where PickingListName=@PickingListName and IsComBack=1)
	   begin
	        set @I_ReturnMessage = 'ServerMessage:发料单已无可退数量,请重新选择发料单!'
	        return -1  
	   end
	end
	else
	begin
	     if isnull(@BillTypeDes,'')<>'202' AND @I_OrBitUserName <> '1001942'
		 begin
		    set @I_ReturnMessage = 'ServerMessage:发料单为空,移动类型只能选择202'
	        return -1  
		 end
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
	--申请零星退料单号

	EXEC [dbo].[TxnBase_BillNewSN]
					@BillName = 'LXProductBack',				
					@NewSN = @NewProductBackName OUTPUT
    
    if not exists(SELECT LXProductBackId FROM LXProductBack WHERE LXProductBackId=@I_PKId)
		begin
		Insert into LXProductBack(
				 LXProductBackId,
				 FactoryId,
				 DivisionId,
				 ProductBackName,
				 ProductBackStatus,
				 ProductBackType,
				 ProductBackDesc,
				 OACreateUserName,
				 OACreateDate,
				 UserId,
				 GoodOrBadProduct,
				 PickingListName,
				 TradingPartner,
				 BackVendorId
      )Values(
				 @I_PKId,
				 @FactoryId,
				 @DivisionId,
				 @NewProductBackName,
				 '10',
				 @ProductBackType,
				 @ProductBackDesc,
				 @I_OrBitUserName,
				 @OACreateDate,
				 @I_OrBitUserId,
				 @GoodOrBadProduct,
				 @PickingListName,
				 @LXOACreateUserName,
				 @VendorId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
		     if exists(SELECT 1 FROM LXProductBack WHERE LXProductBackId=@I_PKId and ProductBackStatus<>'10')
			 begin
			     set @I_ReturnMessage = 'ServerMessage:零星退料单的状态不是待审批,不能修改数据!'
	             return -1
			 end
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update LXProductBack set 
			    ProductBackStatus=@ProductBackStatus,
			    ProductBackType=@ProductBackType,
			    ProductBackDesc=@ProductBackDesc,
			    OACreateUserName=@I_OrBitUserName,
			    OACreateDate=@OACreateDate,
				PickingListName=@PickingListName,
				TradingPartner=@LXOACreateUserName,
				GoodOrBadProduct=@GoodOrBadProduct WHERE LXProductBackId=@I_PKId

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



