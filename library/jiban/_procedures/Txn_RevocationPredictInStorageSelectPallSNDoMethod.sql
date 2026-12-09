

-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.11.14>
-- Description:	预入库 撤销选择栈板号
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_RevocationPredictInStorageSelectPallSNDoMethod]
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
@I_Parameter nvarchar(max)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @return_value INT
     DECLARE @cnt INT = 0
	 DECLARE @instockqty INT = 0
	 DECLARE @PredictInStorageId VARCHAR(12)=''
	 DECLARE @PredictInStorageItemPalletSNId varchar(12)
	set @return_value=-1


	IF @I_Sender ='ReActiverReturnStep' 
	BEGIN
	  IF  @I_OrBitUserName NOT IN ('YF1002','1001942')
	  BEGIN
	     RETURN -1
	  END
	   DECLARE @lotsn VARCHAR(50) =''
	   DECLARE @date DATETIME = GETDATE()
	   DECLARE @i INT  = 0
	   DECLARE @workflowid VARCHAR(12) =''
	   DECLARE @moid VARCHAR(12) =''
	   DECLARE @moname VARCHAR(20)=''
	   DECLARE @SoName VARCHAR(20)=''
	   DECLARE @Productid VARCHAR(12) =''
	   DECLARE @workflowstepid VARCHAR(12) =''
	   DECLARE @Specificationid VARCHAR(12)=''
	   DECLARE @Interface_MOInStorageId VARCHAR(12)=''
	   DECLARE @postqty DECIMAL(18,4) =0
	   DECLARE @totalpostqty DECIMAL(18,4)=0
	   DECLARE @receivedqty DECIMAL(18,4) =0
	   DECLARE @moremainqty DECIMAL(18,4) =0
	
	   DECLARE @PrePallet TABLE(id INT IDENTITY(1,1),PrePalltesnid VARCHAR(12))
	   DECLARE @id INT =0
	   DECLARE @maxid INT = 0

	   INSERT INTO @PrePallet ( PrePalltesnid )
	      SELECT PredictInStorageItemPalletSNId FROM dbo.PredictInStorageItemPalletSN 
		   WHERE PredictInStorageId = @I_ParentPKId AND IsSelect = 0 

	   
       IF NOT EXISTS(SELECT TOP  1 1 FROM @PrePallet)
	   BEGIN
           set @I_ReturnMessage='ServerMessage:没有处理记录！'
	       RETURN -1
	   END
       SELECT @maxid = MAX(id) FROM @PrePallet
	   SET @i = 1
       WHILE @i <= @maxid
	   BEGIN
	      SELECT @PredictInStorageItemPalletSNId = PrePalltesnid FROM @PrePallet WHERE id = @i
	   SELECT @postqty = COUNT(1) FROM dbo.PredictInStorageItemLot WHERE PredictInStorageItemPalletSNId =@PredictInStorageItemPalletSNId 
	   CREATE TABLE #instockmo (id INT IDENTITY(1,1),moname VARCHAR(20),qty DECIMAL(18,4))
	   IF ISNULL(@postqty,0) =0 
       BEGIN
         set @I_ReturnMessage='ServerMessage:数量不能为0！'
	     RETURN -1
	   end
	 --  RETURN 0
	  SELECT @PredictInStorageId= PredictInStorageId FROM dbo.PredictInStorageItemPalletSN 
	  WHERE PredictInStorageItemPalletSNId = @PredictInStorageItemPalletSNId AND ISNULL(AffirmResult,0) <> 1
	  IF ISNULL(@PredictInStorageId,'') =''
	  BEGIN
         set @I_ReturnMessage='ServerMessage:不能重复提交0！'
	     RETURN -1
	  end

	  SELECT @Productid = ProductId,@soname = SOName FROM dbo.PredictInStorage 
	  WHERE PredictInStorageId = @PredictInStorageId  
	  
	 INSERT INTO #instockmo ( moname, qty )
	  SELECT  moname, MOQtyRequired - ISNULL(MOQtyDone,0) AS qty 
	   FROM mo WHERE SOName = @soname AND ProductId = @Productid  AND MOQtyRequired > ISNULL(MOQtyDone,0)
	  IF NOT EXISTS(SELECT * FROM #instockmo)
	  BEGIN
         INSERT INTO #instockmo ( moname, qty )
	       SELECT  moname, MOQtyRequired - ISNULL(MOQtyDone,0) AS qty 
	          FROM mo WHERE moname = @soname  
	  end
	 IF NOT  EXISTS(SELECT * FROM #instockmo)
	  BEGIN
	     set @I_ReturnMessage='ServerMessage:无工单分配'
	     RETURN -1
	  END
	   WHILE @postqty > 0  AND EXISTS(SELECT * FROM #instockmo)
	   begin
	      SELECT TOP 1 @moremainqty = qty,@moname=moname FROM #instockmo
		  IF @moremainqty >= @postqty 
		     SET @receivedqty = @postqty
		  ELSE 
		    SET @receivedqty = @moremainqty
		SET @totalpostqty = @totalpostqty + @receivedqty
		 IF ISNULL(@receivedqty,0) > 0 
		 begin

	        EXEC SysGetObjectPKId  '' ,'Interface_MOInStorage' , @Interface_MOInStorageId OUTPUT;   
                                INSERT  INTO Interface_MOInStorage ( Interface_MOInStorageId, PredictInStorageId, MOName,
                                                                     MoveType, InStorageQty, ModifyDate, CreateDate,ExecStatus)
                                VALUES  ( @Interface_MOInStorageId, @PredictInStorageId, @MOName, '101',
                                          @receivedqty , GETDATE(), GETDATE(),'5' );
		SET @postqty = @postqty - @receivedqty		
		UPDATE #instockmo SET qty = qty - @receivedqty   WHERE moname = @moname  
		END
        ELSE
        BEGIN
           BREAK
		End
	  END
	 
      IF @postqty > 0
	  BEGIN
        UPDATE dbo.PredictInStorageItemPalletSN SET AffirmResult = 2,AffirmDate= GETDATE() WHERE PredictInStorageItemPalletSNId = @PredictInStorageItemPalletSNId
		UPDATE dbo.PredictInStorage  SET AffirmResult = 2 WHERE PredictInStorageId = @PredictInStorageId
	  END
      ELSE
      BEGIN
        UPDATE dbo.PredictInStorageItemPalletSN SET AffirmResult = 1,IsSelect = 1 WHERE PredictInStorageItemPalletSNId = @PredictInStorageItemPalletSNId
		UPDATE dbo.PredictInStorage  SET AffirmResult = 1 WHERE PredictInStorageId = @PredictInStorageId
	  END
	  DROP TABLE #instockmo
	  SET @I = @I + 1
     end
	 set @I_ReturnMessage='ServerMessage:已生成入库记录！'+ CONVERT(CHAR,@totalpostqty)+'/' + @moname


	  RETURN 0
	end


	--检查元对象方法用户授权
	exec @return_value=[dbo].[MetadataPermissionCheckDoMethod]
		@I_ReturnMessage=@I_ReturnMessage output,
		@I_OrBitUserId=@I_OrBitUserId,
		@I_OrBitUserName=@I_OrBitUserName,
		@I_Sender=@I_Sender

	if @return_value=-1
	begin
		set @I_ReturnMessage=@I_ReturnMessage
		return -1
	end
	
	--declare @PredictInStorageItemPalletSNId char(12)=''
	declare @PalletSN nvarchar(100)=''
	
	IF @I_Sender ='ReActiverPalletsn'
	BEGIN
	     DECLARE @LIST TABLE(ITEMID VARCHAR(12))
	   IF ISNULL(@I_Parameter,'') <>''
	   BEGIN	 
	   INSERT INTO @LIST ( ITEMID )
	     SELECT * FROM dbo.ConvertParameterToTable(@I_Parameter,';')
	   END
	   ELSE
	   BEGIN
	      INSERT INTO @LIST ( ITEMID ) VALUES(@I_PKid)
	   END
	   DECLARE mycursor CURSOR FOR SELECT itemid FROM @LIST
	   OPEN mycursor
	    FETCH next from mycursor	 into  @I_PKid
	    WHILE @@FETCH_STATUS = 0  
	    BEGIN        
		      SELECT @cnt = CurrentQty  FROM dbo.PredictInStorageItemPalletSN  WHERE PredictInStorageItemPalletSNId = @I_PKid
			SET @instockqty = 0
		    SELECT  @instockqty = COUNT(1) FROM dbo.PredictInStorageItemLot a 
		      INNER JOIN dbo.WW_FGInventory b ON b.lotsn = a.lotsn AND b.IsCancel = 0
	    	WHERE PredictInStorageItemPalletSNId = @I_PKid
			
			 IF @instockqty>= @cnt
		    BEGIN
            UPDATE dbo.PredictInStorageItemPalletSN SET Instockqty = @instockqty WHERE PredictInStorageItemPalletSNId = @I_PKid
		    END
		    ELSE
            begin
              UPDATE dbo.PredictInStorageItemPalletSN SET AffirmResult = 0,Instockqty = @instockqty WHERE PredictInStorageItemPalletSNId = @I_PKid
		    end
	       FETCH next from mycursor	 into  @I_PKid
	   END
	   CLOSE mycursor
       DEALLOCATE mycursor 
		 set @I_ReturnMessage='ServerMessage:栈板激活成功！'
   	     return 0        

	end

	if not exists(SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';'))
	begin
	     set @I_ReturnMessage='ServerMessage:请点击选择区域！'
   	     return -1

	end

	--判断数据是否有问题
	DECLARE cursor2 CURSOR  FOR
	SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';')
	OPEN cursor2
	fetch next from cursor2	 into  @PredictInStorageItemPalletSNId
	while @@FETCH_STATUS = 0  
	begin

		 if not exists(select 1 from  PredictInStorageItemPalletSN where PredictInStorageItemPalletSNId=@PredictInStorageItemPalletSNId and IsSelect=1 and IsCancel=0)
		 begin
	
				select @PalletSN =PalletSN from PredictInStorageItemPalletSN where PredictInStorageItemPalletSNId=@PredictInStorageItemPalletSNId and IsSelect=0 and IsCancel=0
				set @I_ReturnMessage='ServerMessage:栈板号【 '+@PalletSN+' 】没有选择确认，不能撤销'
				return -1 
		 end
		 if  exists(select 1 from  PredictInStorageItemPalletSN where PredictInStorageItemPalletSNId=@PredictInStorageItemPalletSNId and IsSelect=1 and AffirmResult='1' and IsCancel=0)
		 begin
	
				select @PalletSN =PalletSN from PredictInStorageItemPalletSN where PredictInStorageItemPalletSNId=@PredictInStorageItemPalletSNId and IsSelect=1 and AffirmResult='1' and IsCancel=0
				set @I_ReturnMessage='ServerMessage:栈板号【 '+@PalletSN+' 】已经确认入库，不能撤销'
				return -1 
		 end

    	fetch next from cursor2	 into  @PredictInStorageItemPalletSNId
	end
	CLOSE cursor2
    DEALLOCATE cursor2 

	DECLARE cursor1 CURSOR  FOR
	SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';')
	OPEN cursor1
	fetch next from cursor1	 into  @PredictInStorageItemPalletSNId
	while @@FETCH_STATUS = 0  
	begin
  
		   update PredictInStorageItemPalletSN set IsSelect=0 where PredictInStorageItemPalletSNId=@PredictInStorageItemPalletSNId   and IsSelect=1 and IsCancel=0

    	fetch next from cursor1	 into  @PredictInStorageItemPalletSNId
	end
	CLOSE cursor1
    DEALLOCATE cursor1 

	 set @I_ReturnMessage='ServerMessage:撤销成功！'
	 return 0

END
 









