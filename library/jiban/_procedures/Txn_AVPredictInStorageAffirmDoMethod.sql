

-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.11.14>
-- Description:	AV  预入库确认
-- =============================================
CREATE  PROCEDURE  [dbo].[Txn_AVPredictInStorageAffirmDoMethod]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@WareHouseName nvarchar(50)='',  --仓库
@PersonNumber nvarchar(50)='',   --员工号
@CellName nvarchar(500)=''       --库位
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--基本信息

    declare @return_value int=-1
	declare @MESTxnObjectName nvarchar(50)='FG InStorage'
	declare @TxnCode nvarchar(50)='DC'
	declare @LotId char(12)=''
	declare @LotSN nvarchar(50)=''
	declare @PalletSN nvarchar(50)=''
	declare @LotStatus char(1)=''
	declare @ProductId char(12)=''
	declare @MOId char(12)=''
	declare @WorkflowId char(12)=''
	declare @SpecificationId char(12)=''
	declare @WorkflowStepId char(12)=''
	declare @WorkcenterId char(12)=''   --线别
	declare @MOName nvarchar(50)=''     --工单
	declare @Interface_MOInStorageId char(12)=''


	declare @WW_FGInventoryId char(12)=''
	declare @ProductName nvarchar(50)=''
	declare @InStorageQty int=0        --确认入库数量
	declare @NowDate nvarchar(50)=Convert(varchar,GETDATE(),23)
	declare @LotQty int=0
	declare @StartTime datetime=getdate()
	declare @EndTime datetime =null

	--数据链
	declare 
		@InStoragePlace nvarchar(50)='',
		@DataChainId char(12)='',
		@DataChainInStorageId char(12)=''

	--锁住存储过程
	declare @SystemMethodLockId char(12)=''
	declare @OrderName nvarchar(50)=''

	--库位信息
	declare 
		@IsCellManage bit =0,
		@CellId char(12)='',
		@IsAllProduct bit=0

	--判断为空
    if ISNULL(@PersonNumber,'')=''
	begin
		set @I_ExceptionFieldName='PersonNumber'
		set @I_ReturnMessage='ServerMessage:请输入工号!，请检查!'
		return -1
	end

	if not exists(select 1 from PersonInfo where PersonNumber=@PersonNumber and IsActivity=1)
	begin
		set @I_ExceptionFieldName='PersonNumber'
		set @I_ReturnMessage='ServerMessage:员工工号 ['+@PersonNumber+'] 无效，请检查!'
		return -1
	end

    if ISNULL(@WareHouseName,'')='' 
	begin
		set @I_ExceptionFieldName='WareHouseName'
		set @I_ReturnMessage='ServerMessage:请选择仓库编码!'
		return -1
	end
	
	--判断是否选择√ 同时是否有待确认
	if not exists(select 1  from PredictInStorageItemPalletSN 
		inner join PredictInStorage on PredictInStorage.PredictInStorageId=PredictInStorageItemPalletSN.PredictInStorageId 
		and PredictInStorage.PredictInStorageId=@I_ParentPKId  and PredictInStorage.IsCancel=0 
		where PredictInStorageItemPalletSN.IsSelect=1  and PredictInStorageItemPalletSN.AffirmResult=0 and PredictInStorageItemPalletSN.IsCancel=0)
	begin
	    set @I_ReturnMessage='ServerMessage:当前没有待确认入库，请检查!'
		return -1
	end

	--确认入库表
	declare @T table(
		MOId char(12),
		ProductId char(12),
		LotId char(12),
		LotSN nvarchar(50),
		PalletSN nvarchar(50)
	)

	--insert into @T(MOId,ProductId,LotId,LotSN,PalletSN)
	--select 
	--	PredictInStorage.MOId,
	--	PredictInStorage.ProductId, 
	--	ShipBox.LotId,
	--	ShipBox.LotSN,
	--	ShipPallet.PalletSN
	--from ShipBox
	--inner join ShipPallet on ShipPallet.BoxSN=ShipBox.BoxSN
	--inner join PredictInStorageItemPalletSN on PredictInStorageItemPalletSN.PalletSN=ShipPallet.PalletSN 
	--	and PredictInStorageItemPalletSN.IsSelect=1 and PredictInStorageItemPalletSN.AffirmResult=0 and PredictInStorageItemPalletSN.IsCancel=0
	--inner join PredictInStorage on PredictInStorage.PredictInStorageId=PredictInStorageItemPalletSN.PredictInStorageId and PredictInStorage.IsCancel=0
	--where PredictInStorage.PredictInStorageId=@I_ParentPKId and ShipBox.IsCancel=0 and ShipPallet.IsCancel=0

	insert into @T(MOId,ProductId,LotId,LotSN,PalletSN)
	select 
		PredictInStorage.MOId,
		PredictInStorage.ProductId, 
		PredictInStorageItemLot.LotId,
		PredictInStorageItemLot.LotSN,
		PredictInStorageItemLot.PalletSN
	from PredictInStorageItemLot
	
	inner join PredictInStorageItemPalletSN on PredictInStorageItemPalletSN.PredictInStorageItemPalletSNId=PredictInStorageItemLot.PredictInStorageItemPalletSNId 
		and PredictInStorageItemPalletSN.IsSelect=1  and PredictInStorageItemPalletSN.AffirmResult=0 and PredictInStorageItemPalletSN.IsCancel=0
	inner join PredictInStorage on PredictInStorage.PredictInStorageId=PredictInStorageItemPalletSN.PredictInStorageId and PredictInStorage.IsCancel=0
	where PredictInStorage.PredictInStorageId=@I_ParentPKId and PredictInStorageItemLot.IsCancel=0

	--是否库位管理
	select @IsCellManage=ISNULL(Workcenter.IsCellManage,0)  from Workcenter where Workcenter.WorkcenterName=@WareHouseName
	
	if @IsCellManage=1
	begin
		if ISNULL(@CellName,'') = ''
		begin
			set @I_ReturnMessage= 'ServerMessage:请输入库位条码!'
			return -1
		end
		
		if  not exists(select 1 from Cell where CellName=@CellName and IsActivity=1)
		begin		
			set @I_ReturnMessage='ServerMessage:输入库位信息'+@CellName+'无效!'
			return -1
		end

		select	@CellId=CellId,@IsAllProduct=IsAllProduct from Cell	where CellName=@CellName
	end

	--检查成品的状态、规程
	declare cursor1 cursor for 
	select distinct LotId,PalletSN from @T
	open cursor1 
	fetch next from cursor1 
	into @LotId ,@PalletSN
	while @@FETCH_STATUS = 0 
	begin 
	    --获取 Lot 信息
		select 
			@LotSN=LotSN,
			@LotStatus=LotStatus,
			@ProductId=ProductId,
			@SpecificationId=SpecificationId,
			@WorkflowStepId=WorkflowStepId 
		from Lot 
		where LotId=@LotId

		--检查资源或者用户是否允许操作此规程
		exec @return_value=dbo.[SysCheckSpecification]
			@I_ReturnMessage=@I_ReturnMessage output,
			@WorkcenterId=@WorkcenterId output,
			@LotId=@LotId,
			@I_OrBitUserId=@I_OrBitUserId,
			@I_OrBitUserName=@I_OrBitUserName,
			@I_ResourceId=@I_ResourceId,
			@I_ResourceName=@I_ResourceName,
			@SpecificationId=@SpecificationId,
			@MESTxnObjectName=@MESTxnObjectName

		if @return_value=-1
		begin
			set @I_ReturnMessage=@I_ReturnMessage
			return -1
		end

		--品号
		select @ProductName=[dbo].[RemoveZero](ProductRoot.ProductName) 
		from Product
		inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where Product.ProductId=@ProductId

		--判断存放的产品是否正确
		if @IsCellManage=1 and @IsAllProduct=0 
		begin
			if not exists(select 1 from Cell_Product where CellId=@CellId and ProductId=@ProductId)
			begin
				set @I_ReturnMessage='ServerMessage:成品的产品编码：'+@ProductName+'未维护到库位：'+@CellName+' 请检查!'
				return -1
			end
		end

		--判断是否允许入库 @WareHouseName 1001 1002
		--抽检
		--AV 入库
		if @WareHouseName ='AV 成品仓' and exists(select 1 from UserCode where ParentUserCodeId='URC10000010N' and UserCodeName='AV 总装 OQA是否管控'  and UserCodeDescription='是' )
		begin
			if  not exists (select 1 from OQACheckItem  
				inner join ShipBox on ShipBox.LotSN=OQACheckItem.LotSN and ShipBox.IsCancel=0
				inner join ShipPallet on ShipPallet.BoxSN=ShipBox.BoxSN and ShipPallet.IsCancel=0 and ShipPallet.PalletSN=@PalletSN
				where  OQACheckItem.Iscancel =0)
			begin
				set @I_ReturnMessage='ServerMessage:栈板 SN ['+@PalletSN+'] 没有抽检，不能入库！！！'
				return -1
			end

			if  exists (select 1 from OQACheckItem 
				inner join OQAOrder on OQAOrder.OQAOrderId=OQACheckItem.OQAOrderId and OQAOrder.AffirmResult=2  and OQAOrder.IsCancel=0 
				inner join ShipBox on ShipBox.LotSN=OQACheckItem.LotSN and ShipBox.IsCancel=0
				inner join ShipPallet on ShipPallet.BoxSN=ShipBox.BoxSN and ShipPallet.IsCancel=0 and ShipPallet.PalletSN=@PalletSN     
				where   OQACheckItem.Iscancel =0)
			begin
				set @I_ReturnMessage='ServerMessage:栈板 SN ['+@PalletSN+'] 不合格，不能入库！！！'
				return -1
			end

			if  exists (select 1 from OQACheckItem 
				inner join OQAOrder on OQAOrder.OQAOrderId=OQACheckItem.OQAOrderId and OQAOrder.AffirmResult=0
				inner join ShipBox on ShipBox.LotSN=OQACheckItem.LotSN and ShipBox.IsCancel=0
				inner join ShipPallet on ShipPallet.BoxSN=ShipBox.BoxSN and ShipPallet.IsCancel=0 and ShipPallet.PalletSN=@PalletSN
				where OQACheckItem.Iscancel =0)
			begin
				set @I_ReturnMessage='ServerMessage:栈板 SN ['+@PalletSN+'] 已抽检没有判断，不能入库！！！'
				return -1
			end
		end
			
		fetch next from cursor1 
		into @LotId,@PalletSN   
	end
	close cursor1 
	deallocate cursor1 

	--检查事务是否被锁定
	select @OrderName=OrderName from  PredictInStorage where PredictInStorageId=@I_ParentPKId

	if exists(select 1 from SystemMethodLock where MethodName=@I_Sender and FlagName=@OrderName)
	begin
		set @I_ReturnMessage='ServerMessage:此操作正在执行中，已被锁定，不允许重复操作!'
		return -1
	end

	--创建方法事务锁记录
	exec SysGetObjectPKId '','SystemMethodLock',@SystemMethodLockId output
	insert into SystemMethodLock(
			SystemMethodLockId,
			MethodName,
			FlagName,
			IsLock,
			LockDate,
			UserId,
			ResourceId
			)
		values(
			@SystemMethodLockId,
			@I_Sender,
			@OrderName,
			1,
			GETDATE(),
			@I_OrBitUserId,
			@I_ResourceId
			)

	--插入成品入库表
	declare cursor2 cursor for 
	select distinct LotId from @T
	open cursor2 
	fetch next from cursor2  
	into @LotId 
	while @@FETCH_STATUS = 0 
	begin 
	    --获取 Lot 信息
		select 
			@LotSN=LotSN,
			@MOId=MOId,
			@LotQty=Qty,
			@LotStatus=LotStatus,
			@ProductId=ProductId,
			@WorkflowId=WorkflowId,
			@SpecificationId=SpecificationId,
			@WorkflowStepId=WorkflowStepId 
		from Lot 
		where LotId=@LotId

		--检查是否有批号已经入库
		if exists(select 1 from WW_FGInventory where WW_FGInventory.LotId=@LotId and WW_FGInventory.IsCancel=0)
		begin
			update WW_FGInventory set IsCancel=1 where WW_FGInventory.LotId=@LotId and WW_FGInventory.IsCancel=0
		end

		--产生DataChain返回数据链Id
		EXEC	[dbo].[TxnBase_DataChainMainLine]
			@DataChainId = @DataChainId OUTPUT,
			@TxnCode ='DC',
			@I_PlugInCommand = @I_PlugInCommand,
			@I_OrBitUserId = @I_OrBitUserId,
			@I_ResourceId = @I_ResourceId,
			@LotId = @LotId,
			@MOId= @MOId,
			@ProductId = @ProductId,
			@WorkcenterId = @WorkcenterId,
			@SpecificationId = @SpecificationId,
			@WorkflowStepId = @WorkflowStepId

		--插入入库数据链
		select top 1 @InStoragePlace=CustomerInspection.InStoragePlace  from CustomerInspection
		inner join CustomerInspectionItem on CustomerInspectionItem.CustomerInspectionId=CustomerInspection.CustomerInspectionId and CustomerInspectionItem.IsCancel=0
		inner join CustomerInspectionItemLot on CustomerInspectionItemLot.CustomerInspectionItemId=CustomerInspectionItem.CustomerInspectionItemId
		where CustomerInspectionItemLot.LotId=@LotId and CustomerInspectionItemLot.IsCancel=0

		EXEC [dbo].[SysGetObjectPKId] @ObjectName = 'DataChainInStorage', @PKID=@DataChainInStorageId OUTPUT
		insert into DataChainInStorage(DataChainInStorageId,DataChainId,LotId,ProductId,MOId,WorkflowId,SpecificationId,WorkflowStepId,WorkcenterId,InStoragePlace,InDate,InUser)
		values(@DataChainInStorageId,@DataChainId,@LotId,@ProductId,@MOId,@WorkflowId,@SpecificationId,@WorkflowStepId,@WorkcenterId,@InStoragePlace,GETDATE(),@PersonNumber)

		--写入成品库存表
		exec SysGetObjectPKid '','WW_FGInventory',@WW_FGInventoryId OUTPUT            
		insert into WW_FGInventory(
				WW_FGInventoryId,
				LotId,
				LotSN,
				LotQty,
				LotStatus,
				ProductId,
				MOId,
				StorageStatus,
				InDate,
				InUser,
				InStepId,
				WorkcenterId,
				CellId)
			values(
				@WW_FGInventoryId,
				@LotId,
				@LotSN,
				@LotQty,
				@LotStatus,
				@ProductId,
				@MOId,
				'1',
				GETDATE(),
				@PersonNumber,
				@WorkflowStepId,
				@WorkcenterId,
				@CellId)
			
		--传送 LotSN				
		EXEC [dbo].[TxnBase_LotMove]
			@I_ReturnMessage = @I_ReturnMessage OUTPUT,
			@I_PlugInCommand = @I_PlugInCommand,
			@I_OrBitUserId = @I_OrBitUserId,
			@I_ResourceId = @I_ResourceId,
			@LotSN = @LotSN 

		fetch next from cursor2 
		into @LotId     
	end
	close cursor2 
	deallocate cursor2 

	--获取当次确认入库数量
	select @InStorageQty=ISNULL(COUNT(distinct LotId),0) from @T

	select @MOName=MOName from MO where MOId=@MOId

	--写入工单入库信息
	--if exists(select 1 from Interface_MOInStorage where MOName=@MOName)
	--begin
	--	update Interface_MOInStorage set InStorageQty=InStorageQty+@InStorageQty where MOName=@MOName
	--end
	--else
	--begin
	--     exec SysGetObjectPKid '','Interface_MOInStorage',@Interface_MOInStorageId OUTPUT   
	--	 insert into Interface_MOInStorage(Interface_MOInStorageId,MOName,MoveType,InStorageQty,ModifyDate,CreateDate)
	--	 values(@Interface_MOInStorageId,@MOName,'101',@InStorageQty,GETDATE(),GETDATE())
	--end

	--跟新入库状态
	update PredictInStorageItemPalletSN set 
		AffirmResult='1',
		PredictInStorageItemPalletSN.AffirmOperator=@PersonNumber,
		AffirmDate=GETDATE()
	where PredictInStorageItemPalletSNId in( 
	select PredictInStorageItemPalletSNId  from PredictInStorageItemPalletSN 
	inner join PredictInStorage on PredictInStorage.PredictInStorageId=PredictInStorageItemPalletSN.PredictInStorageId 
	where PredictInStorage.PredictInStorageId=@I_ParentPKId and PredictInStorage.IsCancel=0 and PredictInStorageItemPalletSN.IsSelect=1 
		and PredictInStorageItemPalletSN.AffirmResult=0 and PredictInStorageItemPalletSN.IsCancel=0)

    --删除方法事务锁记录
	delete SystemMethodLock where SystemMethodLockId=@SystemMethodLockId

	set @EndTime=GETDATE()

	set @I_ReturnMessage= 'ServerMessage:入库确认成功! 本次入库数量：【'+CAST(@InStorageQty as varchar)+'】 请核对下实物数量是否一致 . 耗时 '+CAST(DATEDIFF(SECOND,@StartTime,@EndTime) as varchar)+' 秒.'

	return 0

END
 









