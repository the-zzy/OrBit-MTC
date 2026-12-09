

--exec PDA_KDPalletScan02
--@I_Sender = 'PalletQtyShow',
--@PalletSN='PZZ213000063200002'
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2019.12.10>
-- Description:	散件装栈扫描
-- =============================================
CREATE PROCEDURE  [dbo].[PDA_KDPalletScan02]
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
@I_Parameter nvarchar(100)='',      --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@SOName nvarchar(50)='',
@Operator nvarchar(50)='',
@PalletSN nvarchar(50)='',
@Qty int=0


AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	declare @Enter nvarchar(50)=''
	declare @MOId nchar(12)=''
	declare @MOName nvarchar(50)=''
	declare @LGORT nvarchar(50)=''
	declare @KDShipPalletScanId nvarchar(50)=''
	declare @KDShipPalletScanItemId nvarchar(50)=''
	declare @ProductName nvarchar(50)=''
	declare @SONameQty int=0
	declare @PalletSNQty int=0
	declare @NowDate datetime=convert(nvarchar,getdate(),23)

	




	IF @I_Sender = 'PalletQtyShow'
	BEGIN
		SELECT CountQty AS Qty FROM KDPalletInfo WHERE PalletSN = @PalletSN and IsCancel=0
		return 0;
	END



	if ISNULL(@Qty,0)<1
	begin
		--返回界面数据
		select '' as Qty
		set @I_ReturnMessage='ServerMessage:数量必须大于零 !'+@Enter
		return -1
	end

	select @SONameQty=sum(OrderQty) from KDOrderInfo where SOName=@SOName 
	if exists(select 1 from KDOrderInfo where  SOName=@SOName and @Qty>@SONameQty)
	begin
		--返回界面数据
		select '' as Qty
		set @I_ReturnMessage='ServerMessage:栈板容量不能大于订单量，请检查!'+@Enter
		return -1
	end

	if exists(select top 1 KDShipPalletScanItemId from KDShipPalletScanItem where PalletSN=@PalletSN and IsCancel=0)
	begin
		--返回界面数据
		select '' as palletSN,'' as Qty
		set @I_ReturnMessage='ServerMessage:栈板号 ['+@PalletSN+'] 已被使用，不允许操作!'
		set @I_ExceptionFieldName='PalletSN'
		return -1
	end

	if exists(select top 1 KDShipPalletScanId from KDShipPalletScan where SOName=@SOName and IsCancel=0 and Qty>=@SONameQty)
	begin
		--返回界面数据
		--select '' as SOName
		set @I_ReturnMessage='ServerMessage:订单号 ['+@SOName+'] 已扫满，不允许操作!'+@Enter
		return -1
	end

	if exists(select 1 from KDPalletInfo where PalletSN=@PalletSN and IsCancel=0 and CountQty<@Qty)
	begin
	select '' as Qty
	set @I_ReturnMessage='ServerMessage:栈板尾数不足，不允许操作!'+@Enter
	return -1
	end

	if not exists(select 1 from KDPalletInfo where PalletSN=@PalletSN and IsCancel=0)
	begin
		--返回界面数据
		select '' as palletSN,'' as Qty
		set @I_ReturnMessage='ServerMessage:栈板号 ['+@PalletSN+'] 无效，请检查!'+@Enter
		return -1
	end

	if not exists(select 1 from PersonInfo where PersonNumber=@Operator)
	begin
		--返回界面数据
		set @I_ReturnMessage='ServerMessage:员工号 ['+@Operator+'] 无效，请检查!'+@Enter
		return -1 
	end

	if not exists(select 1 from KDOrderInfo where SOName=@SOName and left(ProductCode,1)= '7')
	begin
		--返回界面数据
		select '' as SOName
		set @I_ReturnMessage='ServerMessage:订单号 ['+@SOName+'] 无效，请检查!'+@Enter
		return -1
	end

	if not exists(select 1 from MO where SOName=@SOName )
	begin
		--返回界面数据
		select '' as SOName
		set @I_ReturnMessage='ServerMessage:工单无此订单号['+@SOName+']，请检查!'+@Enter
		return -1
	end


	select @ProductName=ProductCode,@MOId=MOId,@MOName=MOName,@LGORT=LGORT from KDOrderInfo a 
	inner join mo b on a.productid=b.ProductId
	where @SOName=b.SOName and left(ProductCode,1)= '7'


	if exists(select 1 from kdshippalletscan where @NowDate=convert(nvarchar,CreateDate,23) and @SOName=SOName and IsCancel=0)
	begin
		exec SysGetObjectPKid '','KDShipPalletScanItem',@KDShipPalletScanItemId OUTPUT
		select @KDShipPalletScanId=KDShipPalletScanId from KDShipPalletScan where SOName=@SOName and @NowDate=convert(nvarchar,CreateDate,23) and IsCancel=0
		insert into KDShipPalletScanItem(KDShipPalletScanItemId,KDShipPalletScanId,PalletSN,Qty)
		values(@KDShipPalletScanItemId,@KDShipPalletScanId,@PalletSN,@Qty)
	end
	else
	begin
		exec SysGetObjectPKid '','KDShipPalletScan',@KDShipPalletScanId OUTPUT
		insert into KDShipPalletScan(
							KDShipPalletScanId,
							SOName,
							PalletSN,
							BoxSN,
							Qty,
							MOId,
							MOName,
							Lgort,
							ProductName,
							ResourceId, 
							UserId
							)
						values(
							@KDShipPalletScanId,
							@SOName,
							@PalletSN,
							@PalletSN,
							@Qty,
							@MOId,
							@MOName,
							@LGORT,
							@ProductName,
							@I_ResourceId,
							@Operator
							)
		exec SysGetObjectPKid '','KDShipPalletScanItem',@KDShipPalletScanItemId OUTPUT   
		insert into KDShipPalletScanItem(KDShipPalletScanItemId,KDShipPalletScanId,PalletSN,Qty)
		values(@KDShipPalletScanItemId,@KDShipPalletScanId,@PalletSN,@Qty)
	end

	select @PalletSNQty=sum(Qty) from KDShipPalletScanItem where KDShipPalletScanId=@KDShipPalletScanId and IsCancel=0
	update KDShipPalletScan set Qty=@PalletSNQty where SOName=@SOName and @NowDate=CONVERT(nvarchar,CreateDate,23) and IsCancel=0
	set @I_ReturnMessage='ServerMessage:装栈 ['+@PalletSN+'] 成功!'+@Enter
	select '' as palletSN,'' as Qty
	return 0
end


