
-- =============================================
-- Author:		<Orbit andraw>
-- Create date: <2016.08.12>
-- Description:	为OrderFieldSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingKDSaveData]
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
@OrderName  nvarchar(50)='',
@SOName nvarchar(50)='',
@MOId char(12)='',
@MOName nvarchar(50)='',
@HwVersion  nvarchar(30)='',
@SwVersion  nvarchar(30)='',
@Destination  nvarchar(50)='',
@FactoryModel  nvarchar(50)='',
@CustomerModel  nvarchar(50)='',
@Quantity  decimal(18,2)=0,	
@IsLock  bit=0,
@IsClose bit=0,
@CreateUserName  nvarchar(50)='',
@ModifyDate  datetime=null,
@CreateDate  datetime=null,
@ModelSettingId  char(12)='',
@ModelName  nvarchar(50)='',
@PackContinuous bit=0,
@PalletContinuous bit=0,
@Customer nvarchar(50)='',
@BoxLotQty int=0,
@BatchNumber nvarchar(50)='',
@RepeatPrintControl bit=1,
@FGWeightMax decimal(18, 2)=0,
@FGWeightMin decimal(18, 2)=0,
@BoxCounter int=0,
@PalletCounter int=0,
@ProductId char(12)='',
@ProductName nvarchar(50)='',
@IsHdden bit=0,
@WorkflowId char(12)='',
@WorkflowName nvarchar(50)=''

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
	declare @PProductName nvarchar(100)=''

	--采集项和规则字段
	declare 
		@Product_CollectSettingId char(12), 
		@Order_CollectSettingId char(12),
		@Order_CollectSettingCheckId char(12),
		@CollectItemId char(12),
		@SpecificationId char(12),
		@ItemProductId char(12),
	    @Sequence int ,
		@CollectGroup nvarchar(50),
		@OrderIsSole bit ,
		@IsEqual bit ,
		@IsEqualStep bit ,
		@PairField nvarchar(50),
		@CollectItemPrefix nvarchar(50),
		@CollectItemLength nvarchar(50),
		@ContainsChar nvarchar(50),
		@StartValue nvarchar(50),
		@AbortValue nvarchar(50)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='OrderFieldSetting'   --这里必须要是当前操作的表名
	set @ModifyType =''

	declare @InterfaceAutoExecId char(12)

	set @InterfaceAutoExecId=''

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	if ISNULL(@SOName,'')=''
	begin
		set @I_ReturnMessage='ServerMessage:请输入销售订单号!'
		set @I_ExceptionFieldName='SOName'
		return -1
	end
	
	if not exists(select 1 from SO where SOName=@SOName) and not exists(select 1 from MO  where SOName=@SOName) 		
	begin
		set @I_ReturnMessage='ServerMessage:销售订单号 ['+@SOName+'] 无效,请重新输入'
		set @I_ExceptionFieldName='SOName'
		return -1
	end

	select @PProductName=[dbo].[RemoveZero](ProductRoot.ProductName) from Product
	inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	where ProductId=@ProductId

	if ISNULL(@WorkflowId,'')=''
	begin
		select @WorkflowId=WorkflowId from Product where ProductId=@ProductId
	end

    if not exists(SELECT OrderFieldSettingId FROM OrderFieldSetting WHERE OrderFieldSettingId=@I_PKId)
	begin
		declare @OrderCount int
		set @OrderCount=0

		if not exists(select 1 from OrderFieldSetting where SOName=@SOName)
			set @OrderName=@SOName+'00'
		else
		begin
			select @OrderCount=ISNULL(COUNT(OrderFieldSettingId),0) from OrderFieldSetting where SOName=@SOName
			if @OrderCount<9
				set @OrderName=@SOName+'0'+CAST(@OrderCount as varchar) 
			else
				set @OrderName=@SOName+CAST(@OrderCount as varchar) 
		end

		if exists(select OrderFieldSettingId from OrderFieldSetting where OrderName=@OrderName and OrderFieldSettingId != @I_PKId)		
		begin
			set @I_ReturnMessage='ServerMessage:订单号不能重复'
			set @I_ExceptionFieldName='OrderName'
			return -1
		end

		--自动复制采集项和规则
		declare Cursor10 cursor for 
	    select Product_CollectSettingId, CollectItemId,Sequence,SpecificationId,ItemProductId,CollectGroup,
			IsSole,IsEqual,IsEqualStep,PairField
		from Product_CollectSetting 
		where ProductId=@ProductId

		open Cursor10 
		fetch next from Cursor10 into @Product_CollectSettingId,@CollectItemId,@Sequence,@SpecificationId,@ItemProductId,
			@CollectGroup,@OrderIsSole,@IsEqual,@IsEqualStep,@PairField 
		while @@FETCH_STATUS = 0 
		begin
			--申请主PK
			EXEC [dbo].[SysGetObjectPKId] @ObjectName = 'Order_CollectSetting', @PKID=@Order_CollectSettingId OUTPUT
			--订单采集项
			insert into Order_CollectSetting( 
					Order_CollectSettingId,
					OrderFieldSettingId,
					Product_CollectSettingId,
					CollectItemId,
					Sequence,
					SpecificationId,
					ItemProductId,
					CollectGroup,
					IsSole,IsEqual,
					IsEqualStep,
					PairField)
				values( 
					@Order_CollectSettingId,
					@I_PKId,
					@Product_CollectSettingId,
					@CollectItemId,
					@Sequence,
					@SpecificationId,
					@ItemProductId,
					@CollectGroup,
					@OrderIsSole,
					@IsEqual,
					@IsEqualStep,
					@PairField )
	                
			--订单采集项规则
			declare Cursor11 cursor for 
			select CollectItemPrefix, CollectItemLength,ContainsChar,StartValue,AbortValue 
			from Product_CollectSettingCheck 
			where Product_CollectSettingId=@Product_CollectSettingId
			open Cursor11 
			fetch next from Cursor11 into @CollectItemPrefix,@CollectItemLength,@ContainsChar,@StartValue,@AbortValue
			while @@FETCH_STATUS = 0 
			begin
				--清除旧的
		        delete  from Order_CollectSetting where OrderFieldSettingId=@I_PKId
				--申请主PK
				EXEC [dbo].[SysGetObjectPKId] '','Order_CollectSettingCheck', @Order_CollectSettingCheckId OUTPUT

				--订单采集项规则
				insert into Order_CollectSettingCheck(
						Order_CollectSettingCheckId,
						Order_CollectSettingId,
						Product_CollectSettingId,
						CollectItemPrefix, 
						CollectItemLength,
						ContainsChar,
						StartValue,
						AbortValue )
					values(
						@Order_CollectSettingCheckId,
						@Order_CollectSettingId,
						@Product_CollectSettingId,
						@CollectItemPrefix,
						@CollectItemLength,
						@ContainsChar,
						@StartValue,
						@AbortValue) 		

				fetch next from Cursor11 
				into @CollectItemPrefix,@CollectItemLength,@ContainsChar,@StartValue,@AbortValue
			end
			close Cursor11 
			deallocate Cursor11 
			
			fetch next from Cursor10 
			into @Product_CollectSettingId,@CollectItemId,@Sequence,@SpecificationId,@ItemProductId,@CollectGroup,
				@OrderIsSole,@IsEqual,@IsEqualStep,@PairField 
		end
		close Cursor10 
		deallocate Cursor10 

		Insert into OrderFieldSetting(
				 OrderFieldSettingId,
				 ModelSettingId,
				 OrderName,
				 SOName,
				 MOId,
				 ProductId,
				 ProductName,
				 HwVersion,
				 SwVersion,
				 Destination,
				 FactoryModel,
				 Customer,
				 CustomerModel,
				 BatchNumber,
				 BoxLotQty,
				 Quantity,
				 PackContinuous,
				 PalletContinuous,
				 FGWeightMax,
				 FGWeightMin,
				 IsLock,
				 RepeatPrintControl,
				 OrderType,
				 WorkflowId,
				 CreateUserId,
				 ModifyUserId
			)Values(
				 @I_PKId,
				 @ModelSettingId,
				 @OrderName,
				 @SOName,
				 @MOId,
				 @ProductId,
				 @PProductName,
				 @HwVersion,
				 @SwVersion,
				 @Destination,
				 @FactoryModel,
				 @BatchNumber, 
				 @Customer,
				 @CustomerModel,
				 @BoxLotQty,
				 @Quantity,
				 @PackContinuous,
				 @PalletContinuous,
				 @FGWeightMax,
				 @FGWeightMin,
				 @IsLock,
				 @RepeatPrintControl,
				 'KD',
				 @WorkflowId,
				 @I_OrBitUserId,
				 @I_OrBitUserId)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		--订单字段设置明细表一起复制
		IF @I_SourcePKId<>''
		BEGIN
			-- 声明表变量
			DECLARE @tempOrderSettingItem TABLE(	
				OrderFieldSettingItemId char(12),
				OrderFieldSettingId char(12),
				FieldSettingId char(12),
				FewHex int,
				AllBits int,
				PrefixBits varchar(50),
				StartBits int,
				Endbits int,
				MinValue varchar(30),
				MaxValue varchar(30),
				IsSole bit
			)

			-- 将源表中的数据插入到表变量中
			INSERT INTO @tempOrderSettingItem(
					OrderFieldSettingItemId,
					OrderFieldSettingId,
					FieldSettingId,
					FewHex,
					AllBits,
					PrefixBits,
					StartBits,
					EndBits,
					MinValue,
					MaxValue,
					IsSole)
			SELECT OrderFieldSettingItemId,OrderFieldSettingId,FieldSettingId,FewHex,AllBits,PrefixBits,StartBits,EndBits,MinValue,MaxValue,IsSole
			FROM dbo.OrderFieldSettingItem
			where OrderFieldSettingId=@I_SourcePKId

			-- 声明变量
			DECLARE @NewOrderFieldSettingItemId char(12),
					@OrderFieldSettingItemId char(12),
					@OrderFieldSettingId char(12),
					@FieldSettingId  char(12),
					@FewHex int,
					@AllBits int,
					@PrefixBits varchar(50),
					@StartBits int,
					@EndBits int,
					@MinValue varchar(30),
					@MaxValue varchar(30),
					@IsSole bit

			--循环追加到订单字段明细表,即和订单一起复制
			WHILE EXISTS(SELECT OrderFieldSettingItemId FROM @tempOrderSettingItem)
			BEGIN
				select top 1 
					@OrderFieldSettingItemId=OrderFieldSettingItemId,
					@OrderFieldSettingId=OrderFieldSettingId,
					@FieldSettingId=FieldSettingId,
					@FewHex= FewHex,
					@AllBits=AllBits,
					@PrefixBits=PrefixBits,
					@StartBits=StartBits,
					@EndBits=EndBits,
					@MinValue=MinValue,
					@MaxValue=MaxValue,
					@IsSole=IsSole 
				FROM @tempOrderSettingItem

				Exec SysGetObjectPKId '','OrderFieldSettingItem',@NewOrderFieldSettingItemId output
				Insert into OrderFieldSettingItem(
						OrderFieldSettingItemId,
						OrderFieldSettingId,
						FieldSettingId,
						FewHex,
						AllBits,
						PrefixBits,
						StartBits,
						EndBits,
						MinValue,
						MaxValue,
						IsSole
					)Values(
						@NewOrderFieldSettingItemId,
						@I_PKId,
						@FieldSettingId,
						@FewHex,
						@AllBits,
						@PrefixBits,
						@StartBits,
						@EndBits,
						@MinValue,
						@MaxValue,
						@IsSole
						)		
												
				DELETE FROM @tempOrderSettingItem WHERE OrderFieldSettingItemId=@OrderFieldSettingItemId
			END	
		END											
	end
    else
	begin
		--锁定，不允许修改
		if exists(select top 1 OrderFieldSettingId from OrderFieldSetting where IsLock=1 and OrderFieldSettingId=@I_PKId)
		begin
			set @I_ReturnMessage='ServerMessage:订单设置已被锁定，不允许修改!'
			return -1
		end
	
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		Update OrderFieldSetting set 
			SOName=@SOName,
			MOId=@MOId,
			ProductId=@ProductId,
			ProductName=@PProductName,
			ModelSettingId=@ModelSettingId,
			HwVersion=@HwVersion,
			SwVersion=@SwVersion,
			Destination=@Destination,
			FactoryModel=@FactoryModel,
			Customer=@Customer,
			CustomerModel=@CustomerModel,
			BatchNumber=@BatchNumber,
			BoxLotQty=@BoxLotQty,
			Quantity=@Quantity,
			PackContinuous=@PackContinuous,
			PalletContinuous=@PalletContinuous,
			IsLock=@IsLock,
			RepeatPrintControl=@RepeatPrintControl,
			FGWeightMax=@FGWeightMax,
			FGWeightMin=@FGWeightMin,
			WorkflowId=@WorkflowId,
			ModifyUserId=@I_OrBitUserId,
			ModifyDate=GETDATE() 
		WHERE OrderFieldSettingId=@I_PKId

		set @ModifyType='Update'
		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

	--创建订单时，要求更新工单数据
	if ISNULL(@MOId,'')<>''
	begin
		select @MOName=MOName from MO where MOId=@MOId
		
		exec SysGetObjectPKId '','InterfaceAutoExec',@InterfaceAutoExecId output
		insert into InterfaceAutoExec(
				InterfaceAutoExecId,
				ItemName,
				ItemValue,
				CreateUserId)
			values(
				@InterfaceAutoExecId,
				'MO',
				@MOName,
				@I_OrBitUserId
				)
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