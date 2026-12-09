

--exec PDA_KDPalletScan02
--@I_Sender = 'PalletQtyShow',
--@PalletSN='PZZ213000063200002'
-- =============================================
-- Author:		<AMTC MHY>
-- Create date: <2020.02.28>
-- Description:	散件装栈扫描
-- =============================================
CREATE PROCEDURE  [dbo].[PDA_KDPalletScanForien]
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
@Boxsn    NVARCHAR(50)='',
@Qty int=0,
@ScanQty  INT =0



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
	DECLARE @PersonName NVARCHAR(50)=''
	DECLARE @ShipPalletid VARCHAR(12)=''
	DECLARE @PalletInfoid VARCHAR(12)=''
	DECLARE @productid VARCHAR(12)=''

	

	--SELECT * FROM dbo.KDPalletInfo WHERE LEFT(KDOrderInfoId,3) = 'BMI' 


	IF @I_Sender = 'PalletQtyShow'
	BEGIN
		SELECT @SONameQty =CountQty,@PalletInfoid = KDPalletInfoId FROM KDPalletInfo WHERE PalletSN = @PalletSN and IsCancel=0 
		   AND ISNULL(@PalletSN,'') <> '' AND LEFT(KDOrderInfoId,3) ='BMI' 
		SELECT @PersonName = personName FROM dbo.PersonInfo WHERE PersonNumber = @Operator AND IsActivity = 1
		IF ISNULL(@Operator,'') =''
		  set @I_ExceptionFieldName ='Operator'
		IF ISNULL(@PalletSN,'') =''
		  set @I_ExceptionFieldName ='PalletSn'
		ELSE
          SET @I_ExceptionFieldName ='BoxSn'
		if isnull(@PalletInfoid,'') <>''
		  select @scanqty = count(1) from CKDPackingBox with(nolock) where KDPalletInfoID = @PalletInfoid
		SELECT @SONameQty AS Qty,@PersonName AS PersonName,@ScanQty  as Scanqty
		
		return 0;
	END

	if ISNULL(@Qty,0)<1
	begin
		--返回界面数据
		select '' as Qty,'' AS PalletSn
		set @I_ReturnMessage='ServerMessage:数量必须大于零 !'+@Enter
		SET @I_ExceptionFieldName ='PalletSn'
		return -1
	end
	if isnull(@qty,0) <= @scanqty 
	begin
	    select '' as Qty,'' AS PalletSn
		set @I_ReturnMessage='ServerMessage:栈板已满不能再继续扫描11 !'+@Enter
		SET @I_ExceptionFieldName ='PalletSn'
		return -1
	end
	if isnull(@PalletSn,'') =''
	begin
	    select '' as Qty,'' AS PalletSn
		set @I_ReturnMessage='ServerMessage:请扫描有效的栈板号 !'+@Enter
		SET @I_ExceptionFieldName ='PalletSn'
		return -1
	END
    SELECT @PalletInfoid= KDPalletInfoId FROM dbo.KDPalletInfo WHERE PalletSN =@PalletSN  and IsCancel=0 
		   AND ISNULL(@PalletSN,'') <> '' AND LEFT(KDOrderInfoId,3) ='BMI' 

	if isnull(@boxsn,'')=''
	begin
	    SELECT '' as boxsn
		set @I_ReturnMessage='ServerMessage:请扫描箱号 !'+@Enter
		SET @I_ExceptionFieldName ='Boxsn'
		return -1
	end
	IF NOT exists(SELECT TOP 1 1 FROM dbo.CKDPackingBox WHERE BOXSN = @BOXSN AND IsCancel = 0)
	BEGIN
	    SELECT '' as boxsn
		set @I_ReturnMessage='ServerMessage:请扫描有效的箱号 !'+@Enter
		SET @I_ExceptionFieldName ='Boxsn'
		return -1
	END 
	IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.CKDPackingBox WHERE BOXSN = @BOXSN AND IsCancel = 0 AND ISNULL(KDPalletInfoId,'') ='')
	begin
	    SELECT '' as boxsn
		set @I_ReturnMessage='ServerMessage:箱号已进行栈板绑定，请确认 !'+@Enter
		SET @I_ExceptionFieldName ='Boxsn'
		return -1
	end
	UPDATE dbo.CKDPackingBox SET KDPalletInfoId = @PalletInfoid WHERE  boxsn = @boxsn AND IsCancel = 0 AND ISNULL(KDPalletInfoId,'') =''
	 -- select * from ckdpacking

	  EXEC SysGetObjectPKId '','ShipPallet',@ShipPalletId output
				insert into ShipPallet(
						ShipPalletId,
						PalletSN,
						BoxSN,
						ResourceId,ProductId,
						UserId
						)
					values(
						@ShipPalletId,
						@PalletSN,
						@boxsn,
						@I_ResourceId,@productid,
						@I_OrBitUserId
						)

	SET @ScanQty = ISNULL(@scanqty,0) + 1
		
	IF @ScanQty >= @qty 
	BEGIN
       SELECT '' AS Palletsn,'' AS Boxsn,'' AS Scanqty,'' AS Qty
	   set @I_ReturnMessage='ServerMessage:装栈 ['+@PalletSN+'] 成功!,并已满栈，请扫新栈板号'+@Enter
	END
    ELSE
    begin
	  SELECT '' as boxsn,@ScanQty AS Scanqty
	  set @I_ReturnMessage='ServerMessage:装栈 ['+@PalletSN+'] 成功!,请扫新箱号'+@Enter
	end
	return 0
end


