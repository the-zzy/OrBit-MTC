
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  6 2020  5:01PM>
-- Description:	为LXProductBackItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LXProductBackItemSaveData]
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
@ProductId  char(12)='',
@ProductName nvarchar(50)='',
@ProductDescription nvarchar(50)='',
@BackWareHouseId  char(12)='',
@BackWareHouse nvarchar(50)='',
@UOMId  char(12)='',
@UOMName nvarchar(50)='',
@BackQty  decimal(18,6)=0,	 
@RetiredQty  decimal(18,6)=0,
@StartUpQty decimal(18,6)=0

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
	declare @LXPickingListId char(12)
	declare @BProductId char(12)
	declare @SureQty decimal(18,6)
	declare @YBackQty decimal(18,6)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='LXProductBackItem'   --这里必须要是当前操作的表名
	set @ModifyType =''
	set @LXPickingListId=''
	set @BProductId=''
	set @SureQty=0
	set @YBackQty=0

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end
	--各种规则检查段开始
	--判断是否有命名冲突
    if exists(select LXProductBackItemId from LXProductBackItem
	where ProductId=@ProductId and LXProductBackItemId!=@I_PKId and LXProductBackId=@I_ParentPKId)		
	begin
	     set @I_ReturnMessage = 'ServerMessage:同一个退料单不允许建相同物料!'
	     return -1
	end
	if exists(select 1 from LXProductBack where LXProductBackId=@I_ParentPKId and ProductBackStatus<>'10')
	begin
		 set @I_ReturnMessage = 'ServerMessage:零星退料单的状态不是待审批,不能新增修改!'
	     return -1
    end
    if not exists(select 1 from LXProductBack where LXProductBackId=@I_ParentPKId and ISNULL(PickingListName,'')<>'')
	begin
	    if @BackQty<=0
	    begin
	       set @I_ReturnMessage = 'ServerMessage:退货数量不能小于等于0!'
	       return -1
	    end
	end
    if not exists(SELECT LXProductBackItemId FROM LXProductBackItem WHERE LXProductBackItemId=@I_PKId)
		begin
		   if exists(select 1 from LXProductBack where LXProductBackId=@I_ParentPKId and ISNULL(PickingListName,'')<>'')
	       begin
		        set @I_ReturnMessage = 'ServerMessage:零星退料单和零星领料单有绑定关系,不能新增,只能一键生成!'
	            return -1
		   end

		   --SELECT *FROM  LXProductBackItem
	--IF  EXISTS(SELECT 1 FROM LXProductBackItem   
	--              INNER JOIN Product ON LXProductBackItem.ProductId = Product.ProductId
	--			  INNER JOIN Workcenter ON LXProductBackItem.BackWareHouseId = Workcenter.WorkcenterId
	--			   WHERE LXProductBackItemId=@I_PKId AND LEFT(prdname,1) = 'K' AND WorkcenterName <> '3013')
	--BEGIN
	--	SET @I_ReturnMessage = 'ServerMessage:此物料为【K】开头物料只允许存放【3013】仓!!!'
	--    RETURN -1
 --   END


    IF EXISTS(SELECT 1 FROM LXProductBack WHERE LXProductBackId = @I_ParentPKId AND GoodOrBadProduct = '良品')
	BEGIN
	    IF LEFT(@ProductName,1)='K'	AND ISNULL(@BackWareHouse , '') <> '3102'
	    BEGIN
			SET @I_ReturnMessage = 'ServerMessage:零星退料单为良品，物料为【K】开头物料只允许存放【3102】仓!!!'
			RETURN -1
        END

		IF LEFT(@ProductName,1)<>'K' AND ISNULL(@BackWareHouse , '') = '3102'
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:零星退料单为良品，物料不为【K】开头，不允许存放【3102】仓!!!'
			RETURN -1
		END
	END


	IF EXISTS(SELECT 1 FROM LXProductBack WHERE LXProductBackId = @I_ParentPKId AND GoodOrBadProduct = '不良品')
	BEGIN
	    IF LEFT(@ProductName,1)='K'	AND ISNULL(@BackWareHouse , '') <> '3103'
	    BEGIN
			SET @I_ReturnMessage = 'ServerMessage:零星退料单为不良品，物料为【K】开头物料只允许存放【3103】仓!!!'
			RETURN -1
        END

		IF LEFT(@ProductName,1)<>'K' AND ISNULL(@BackWareHouse , '') = '3103'
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:零星退料单为不良品，物料不为【K】开头，不允许存放【3103】仓!!!'
			RETURN -1
		END
	END
    


		Insert into LXProductBackItem(
				 LXProductBackItemId,
				 LXProductBackId,
				 ProductId,
				 UOMId,
				 BackQty,
				 BackWareHouseId,
				 UserId
      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @ProductId,
				 @UOMId,
				 @BackQty,
				 @BackWareHouseId,
				 @I_OrBitUserId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			if exists(select 1 from LXProductBackItemLot where LXProductBackItemId=@I_PKId)
			begin
			     set @I_ReturnMessage = 'ServerMessage:零星退料单明细已启动批号,不能修改!'
	             return -1
			end
			if exists(select 1 from LXProductBack where LXProductBackId=@I_ParentPKId and ISNULL(PickingListName,'')<>'')
	        begin
			   select @LXPickingListId=LXPickingListId from LXPickingList where PickingListName=
			   (select top 1 PickingListName from LXProductBack 
			   where LXProductBackId=@I_ParentPKId and ISNULL(PickingListName,'')<>'')
			   if @BackQty<0
	           begin
	              set @I_ReturnMessage = 'ServerMessage:退货数量不能小于0!'
	              return -1
	           end
			   
			   select 
			    @BProductId=ProductId,
			    @YBackQty=isnull(BackQty,0) 
			   from LXProductBackItem 
			   where LXProductBackItemId=@I_PKId

			   select @SureQty=isnull(SureQty,0) 
			    from LXPickingListItem
				where LXPickingListId=@LXPickingListId
			      and ProductId=@BProductId

			   if @BackQty>@SureQty+@YBackQty
			   begin
			      set @I_ReturnMessage = 'ServerMessage:退货数量不能大于['+convert(nvarchar(50),@SureQty+@YBackQty)+']!'
	              return -1
			   end
			   --获更新前的记录
			   EXEC SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

			    
				Update LXProductBackItem set 
			    BackQty=@BackQty,
				BackWareHouseId=@BackWareHouseId,
			    UserId=@I_OrBitUserId WHERE LXProductBackItemId=@I_PKId

				update LXPickingListItem set SureQty=ISNULL(SureQty,0)-(@BackQty-@YBackQty) where LXPickingListItemId=(select 
				LXPickingListItemId from LXPickingListItem where LXPickingListId=@LXPickingListId
			    and ProductId=@BProductId)

			    if not exists(select 1 from LXPickingListItem where LXPickingListId=@LXPickingListId
				and isnull(SureQty,0)<>0)
			    begin
				     update LXPickingList SET IsComBack=1 WHERE LXPickingListId=@LXPickingListId
			    end
		    end
			else
			begin
			    --获更新前的记录
			    EXEC SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

			    Update LXProductBackItem set 
			    LXProductBackId=@I_ParentPKId,
			    ProductId=@ProductId,
			    UOMId=@UOMId,
			    BackQty=@BackQty,
			    BackWareHouseId=@BackWareHouseId,
			    UserId=@I_OrBitUserId WHERE LXProductBackItemId=@I_PKId
			end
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


