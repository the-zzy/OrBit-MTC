

-- =============================================
-- Author:		<OrBit benson>
-- Create Date: <2019.11.22>
-- Description:	CKD散件 预入库确认
-- =============================================
CREATE PROCEDURE [dbo].[Txn_CKDInStorageDoMethod]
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

@Operator nvarchar(50)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @Interface_MOInStorageId nvarchar(50)=''
	declare @SOName nvarchar(50)=''
	DECLARE @KDOrderInfoId NVARCHAR(50)=''
	declare @PalletSn nvarchar(50)=''
	declare @MOName nvarchar(50)=''
	DECLARE @productname VARCHAR(50)=''
	DECLARE @productid VARCHAR(12)=''
	declare @Qty int=0
	DECLARE @moremainqty INT = 0
	declare @KDShippPalletScanId char(12)=''
	declare @KDShippPalletScanitemId char(12)=''
	declare @scanqty DECIMAL(18,4)=0
	DECLARE @return_value INT=0


	--检查元对象方法用户授权
    EXEC @return_value= [dbo].[MetadataPermissionCheckDoMethod]
        @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
        @I_OrBitUserId = @I_OrBitUserId ,
        @I_OrBitUserName = @I_OrBitUserName ,
        @I_Sender = @I_Sender;

    IF @return_value = -1
    BEGIN
        SET @I_ReturnMessage = @I_ReturnMessage;
        RETURN -1;
    END;

	if not exists(select 1  from KDShipPalletScanItem  a
		inner join KDShipPalletScan b on a.KDShipPalletScanId=b.KDShipPalletScanId
		and b.KDShipPalletScanId=@I_ParentPKId  and b.IsCancel=0 
		where a.IsSelect=1  and a.AffirmResult=0 and a.IsCancel=0)
	begin
	    set @I_ReturnMessage='ServerMessage:当前没有待确认入库行项，请检查!'
		return -1
	end

	select 
		@KDShippPalletScanId=KDShipPalletScanId,@SOName=SOName,@PalletSn=PalletSn,@MOName=MOName,@productname = ProductName
	from KDShipPalletScan 
	where KDShipPalletScanId=@I_ParentPKId

	SET @productid =''
	SELECT @productid = DefaultProductId  FROM dbo.ProductRoot WHERE ProductName = @productname

	SELECT @qty = SUM(qty) FROM dbo.KDShipPalletScanItem   WHERE  IsSelect=1  and AffirmResult=0 and IsCancel=0 AND KDShipPalletScanId = @I_ParentPKId


	IF ISNULL(@qty,0) = 0 
	BEGIN
       set @I_ReturnMessage='ServerMessage:当前没有待确认入库行项，请检查!'
		return -1
	END
    IF ISNULL(@productid,'') =''
	BEGIN
        SET @I_ReturnMessage='ServerMessage:没有入库料号，请检查!'
		return -1
	END
	SELECT @moremainqty = SUM(MOQtyRequired - MOQtyDone) FROM mo WHERE ProductId = @productid AND soname = @SOName

	IF @moremainqty < @qty 
	BEGIN
      SET @I_ReturnMessage='ServerMessage:订单【!'+ RTRIM(CONVERT(CHAR,@SOName)) + '】预入库数量超出可入库数量，请检查！'
	  RETURN -1
	END

	


	DECLARE @molist TABLE (id INT IDENTITY(1,1),
	                       moid VARCHAR(12),
						   moname VARCHAR(20),
						   Qty  DECIMAL(18,4),
						   donqty DECIMAL(18,4))


	INSERT INTO @molist (moid,moname,qty,donqty)
	SELECT moid,moname,MOQtyRequired - ISNULL(MOQtyDone,0),0 FROM mo WHERE ProductId = @productid AND soname = @SOName

	DECLARE @moid VARCHAR(12)=''
	DECLARE @splitqty DECIMAL(18,4)=0

	declare cursor1 cursor for
	select KDShipPalletScanItemId,qty from KDShipPalletScanItem where KDShipPalletScanId=@I_ParentPKId AND IsSelect=1  and AffirmResult=0 and IsCancel=0
	open cursor1
	fetch next from cursor1 into @KDShippPalletScanitemId,@scanqty
	while @@FETCH_STATUS = 0 
	begin 	   
	     WHILE @scanqty > 0
	     BEGIN
		    SET @splitqty = 0
			SET @moid = ''
			SET @MOName = ''
	        SELECT TOP 1 @moid = moid,@moname = moname,@splitqty=qty - donqty FROM @molist WHERE qty > donqty
			IF @splitqty >= @scanqty 
			BEGIN
			   exec SysGetObjectPKid '','Interface_MOInStorage',@Interface_MOInStorageId OUTPUT   
			   INSERT into Interface_MOInStorage(Interface_MOInStorageId,PredictInStorageId,MOName,MoveType,InStorageQty,ExecStatus,Msg,ModifyDate,CreateDate)
			    VALUES(@Interface_MOInStorageId,@KDShippPalletScanId,@MOName,'101',@scanqty,'0','',GETDATE(),GETDATE())
              SET @scanqty = 0
			END
            ELSE
            BEGIN
               exec SysGetObjectPKid '','Interface_MOInStorage',@Interface_MOInStorageId OUTPUT   
			  INSERT into Interface_MOInStorage(Interface_MOInStorageId,PredictInStorageId,MOName,MoveType,InStorageQty,ExecStatus,Msg,ModifyDate,CreateDate)
			    VALUES(@Interface_MOInStorageId,@KDShippPalletScanId,@MOName,'101',@splitqty,'0','!',GETDATE(),GETDATE())

			  SET @scanqty = @scanqty - @splitqty
			end
	     END    
		 
	   UPDATE KDShipPalletScanItem set
	       AffirmResult=1,AffirmDate=getdate(),AffirmOperator=@I_OrBitUserName
	       WHERE KDShipPalletScanItemId=@KDShippPalletScanitemId and IsCancel=0
	


	  FETCH next from cursor1 into @KDShippPalletScanitemId,@scanqty
	end
	 CLOSE cursor1
	 DEALLOCATE cursor1



	if exists(select 1 from KDShipPalletScanItem where KDShipPalletScanId=@I_ParentPKId and AffirmResult=1)
	begin
	update KDShipPalletScan set
	    AffirmResult=1
    	where KDShipPalletScanId=@I_ParentPKId and IsCancel=0
	end
	

	if not exists(select 1 from KDShipPalletScanItem where KDShipPalletScanId=@I_ParentPKId and AffirmResult=0)
	begin
	   UPDATE KDShipPalletScan set
	     AffirmResult='2'
	     WHERE KDShipPalletScanId=@I_ParentPKId and IsCancel=0
	end


	set @I_ReturnMessage= 'ServerMessage:入库确认成功. '
	return 0
	END

	--select top 1000 * from Interface_MOInStorage order by CreateDate desc
	--select * from KDShipPalletScan order by createdate desc where SOName='2130001815'
	--select top 1000 * from KDOrderInfo
	--select top 1000 * from KDPalletInfo order by createdate desc
	--select a.KDShipPalletScanId,KDShipPalletScanItemId,a.AffirmResult,b.AffirmResult as item from KDShipPalletScan a inner join KDShipPalletScanItem b on a.KDShipPalletScanId=b.KDShipPalletScanId where b.AffirmResult=1
