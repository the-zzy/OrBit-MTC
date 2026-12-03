
-- =============================================
-- Author:		<amtc mhy>
-- Create date: <2019.08.03>
-- Description:	<CKD 装箱>
-- =============================================
CREATE  PROCEDURE [dbo].[PDA_CKDPacking_Forein]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
--Operator,PickingListName,CustomerName,ScanQty,CKDBoxSn,Customerid,ScanSn
    @PickingListName VARCHAR(30) = '' ,
    @Operator NVARCHAR(10) = '' , -- 工号
	@CustomerId varchar(12)='',
	@CustomerName varchar(30)='',
    @CKDBoxSN VARCHAR(50) = '' , -- 箱号
    @Scansn NVARCHAR(50) = ''  ,        --最小包/外箱 SN
	@scanqty VARCHAR(19)='',
	@BrazilMatIssueid varchar(12)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @return_value INT;
    DECLARE @TxnCode VARCHAR(10);
    DECLARE @MESTxnObjectName NVARCHAR(50);  --事务对象名称
    DECLARE @ProductId CHAR(12);
    DECLARE @ProductName NVARCHAR(50);
    DECLARE @CKDPackingBoxId VARCHAR(12)= '';
    DECLARE @CKDPackingId VARCHAR(50)= '';
	DECLARE @OldPickinglistid VARCHAR(12)=''
	DECLARE @OldPickinglistitemid VARCHAR(12)=''
	DECLARE @Materialissuedid VARCHAR(12)=''
	DECLARE @Lxpklistid  VARCHAR(12)=''
	DECLARE @PickingListId VARCHAR(12)=''
	DECLARE @PickListSeq VARCHAR(10)='001'
	DECLARE @PickigListType VARCHAR(10)='BR'
	DECLARE @DivisionID VARCHAR(12)=''
	DECLARE @Factoryid VARCHAR(12)=''
	DECLARE @Workcenterid VARCHAR(12)=''

    DECLARE @PackingQty INT;
	--DECLARE  @BrazilMatIssueid VARCHAR(12)=''
   
    DECLARE @LotQty NUMERIC(18, 2)= 0;
    DECLARE @MLotStatus VARCHAR(10)= '';
    DECLARE @MProductId VARCHAR(20)= '';
    DECLARE @MProductName VARCHAR(50)= '';
    DECLARE @MLotId VARCHAR(20)= '';
    DECLARE @MOReqQty NUMERIC(18, 2)= 0;
    DECLARE @InBoxQty NUMERIC(18, 2)= 0;
    DECLARE @NeededQty NUMERIC(18, 4) = 0;
    DECLARE @Seq INT= 0;
	DECLARE @fixqty DECIMAL(18,4)=0
	DECLARE @Issuedqty DECIMAL(18,4)=0
	DECLARE @MaterialIssuanceItemLotid VARCHAR(12)=''
	DECLARE @FixLotsn VARCHAR(50)=''
	DECLARE @i INT =0

    SET @return_value = -1;
    SET @I_ExceptionFieldName = 'LotSN';	
    SET @TxnCode = 'DC';
    SET @MESTxnObjectName = '';

	SELECT @DivisionID = DivisionId FROM dbo.SysUser
	WHERE UserName = @I_OrBitUserName

	--转换大写
    SET @Scansn = UPPER(RTRIM(LTRIM(@Scansn)));

	--SELECT * FROM dbo.BrazilMatIssue	    
	----检查资源是否已维护
	
	IF @Operator =''
	begin
	    SELECT  '' AS Operator;
        SET @I_ReturnMessage = 'ServerMessage:请输入你的工号!';
		SET @I_ExceptionFieldName ='Operator'
        RETURN -1; 
	END
	IF ISNULL(@BrazilMatIssueid,'') =''
	BEGIN
        SELECT  '' AS PickingListName;
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请选择出库批次号!';
		SET @I_ExceptionFieldName ='PickingListName'
        RETURN -1; 
	end

	--SELECT * FROM dbo.BrazilMatIssueItem
	SET @Materialissuedid =''
	SET @Lxpklistid =''
	SELECT @Materialissuedid = MaterialIssuanceId
     FROM dbo.BrazilMatIssue WHERE BrazilMatIssueId = @BrazilMatIssueid
	IF ISNULL(@Materialissuedid,'') <> ''
	  SELECT @Lxpklistid = '' FROM dbo.MaterialIssuance WHERE MaterialIssuanceID = @Materialissuedid
	  IF ISNULL(@Materialissuedid,'') <> '' AND ISNULL(@lxpklistid,'') <> '' 
	  BEGIN
	    IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.PickingList WHERE PickingListName = @PickingListName)
		BEGIN
		  SELECT  '' AS PickingListName;
          SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请先同步WMS 的出库信息!';
		  SET @I_ExceptionFieldName ='PickingListName'
           RETURN -1; 
		end
	  end
	

   IF @CKDBoxSN =''    
   BEGIN
      IF NOT EXISTS(SELECT 1 FROM dbo.CKDPackingBox WHERE BrazilMatIssueId = @BrazilMatIssueid AND BoxSn = @Scansn AND IsCancel = 0)
	  BEGIN
         SELECT  '' AS scansn;
         SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请先扫描箱号!';
		 SET @I_ExceptionFieldName ='ScanSN'
         RETURN -1; 
	  END
	  SELECT @scanqty =COUNT(1)  FROM dbo.CKDPacking WHERE BrazilMatIssuedId = @BrazilMatIssueid AND CKDBoxSN = @Scansn

      SELECT @Scansn AS CKDBoxSN,'' AS ScanSN,@scanqty AS scanqty
	  SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请扫描批次号!';
	  SET @I_ExceptionFieldName ='ScanSN'
      RETURN 0;       
   end
 
	

	-- 如果扫描的是清空号码
    IF left(@Scansn,1) NOT IN('B','R','S')
    BEGIN
	   IF EXISTS(SELECT TOP 1 1 FROM dbo.CKDPackingBox WHERE BrazilMatIssueId =@BrazilMatIssueid AND boxsn = @Scansn AND IsCancel = 0)
	   BEGIN
         SELECT @Scansn AS CKDBoxSN,'' AS ScanSN,@scanqty AS scanqty
	     SET @I_ReturnMessage = 'ServerMessage:请扫描批次号!';
	     SET @I_ExceptionFieldName ='ScanSN'
        RETURN 0;     
	   END
       ELSE
       begin
        SELECT  '' AS LotSN, '' AS CKDBoxSN, '' AS MOReqQty, '' AS LotQty, '' AS ProductName;
        SET @I_ReturnMessage = 'ServerMessage: 请扫描库存批号';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
	  end
    END;

	
   IF ISNULL(@CKDBoxSN,'')=''
   BEGIN
       SELECT  '' AS scansn;
         SET @I_ReturnMessage = 'ServerMessage:请先扫描箱号!';
		 SET @I_ExceptionFieldName ='ScanSN'
         RETURN -1; 
   end


	CREATE TABLE #isslotsn (lotsn VARCHAR(50),boxsn VARCHAR(50),objectid VARCHAR(12),pickinglistName NVARCHAR(50),
	                        lotqty DECIMAL(18,4),productid VARCHAR(12),Pickinglistitemid VARCHAR(12),
							PickingListid VARCHAR(12), DC VARCHAR(20))

	
	IF LEFT(@Scansn,1)='B'
	BEGIN
	  --IF EXISTS(SELECT TOP 1 1 FROM dbo.WW_RMInventory WHERE boxsn = @Scansn AND IsCancel = 0)
	  --BEGIN
   --     SET @I_ReturnMessage = 'ServerMessage：箱号：'+ @Scansn+'部份批号已出库！';
   --     SET @I_ExceptionFieldName = 'ScanSN';
   --     RETURN -1;
	  --end
	  INSERT INTO #isslotsn (LotSN,boxsn,productid,lotqty, DC)
	   SELECT lotsn,BoxSN,ProductId,lotqty, ProductionDateCode  FROM dbo.WW_RMInventory WHERE boxsn = @Scansn AND IsCancel = 0

	   IF NOT EXISTS(SELECT 1 FROM #isslotsn)  --raoym  20240605
	   BEGIN
		 INSERT INTO #isslotsn (LotSN,boxsn,productid,lotqty, DC)
	     SELECT lotsn,BoxSN,ProductId,lotqty, ProductionDateCode  FROM dbo.VendorDeliveryItemLot WHERE boxsn = @Scansn AND IsCancel = 0

		 UPDATE A SET A.BOXSN=B.BoxSN FROM dbo.WW_RMInventory A WITH(NOLOCK) INNER JOIN VendorDeliveryItemLot B WITH(NOLOCK) ON B.LOTSN=A.LOTSN 
		 WHERE B.BoxSN = @Scansn AND B.IsCancel=0 AND ISNULL(A.BOXSN,'') = ''
	   END
       ----------------------

	END 
	ELSE
    BEGIN
	   --IF EXISTS(SELECT TOP 1 1 FROM dbo.WW_RMInventory WHERE lotsn = @Scansn )
	   --BEGIN
	   --     SELECT @scanqty = COUNT(1) FROM dbo.CKDPacking  WHERE CKDBoxSN = @CKDBoxSN
		  --  SELECT '' AS Scansn,@scanqty AS scanqty
    --        SET @I_ReturnMessage = 'ServerMessage：批号：'+ @Scansn+'部份批号已出库！';
    --        SET @I_ExceptionFieldName = 'ScanSN';
    --        RETURN -1;
	   --end

	   IF NOT EXISTS(SELECT 1 FROM dbo.WW_RMInventory WHERE lotsn = @Scansn AND IsCancel = 0) 
	   AND EXISTS(SELECT 1 FROM [172.16.8.111].OrBitXIZC.dbo.WW_RMInventory WHERE lotsn =@Scansn AND IsCancel=0)
	   BEGIN
		--raoym 2023-11-01  执行同步
		EXEC dbo.SYNC_WWRMInventoryFromSM @I_ReturnMessage = @I_ReturnMessage OUTPUT, -- nvarchar(max)
		                                  @lotsn = @Scansn                              -- nvarchar(50)
		

	   END
       


      INSERT INTO #isslotsn (LotSN,boxsn,productid,lotqty, DC)
     SELECT lotsn,BoxSN,ProductId,lotqty, ProductionDateCode  FROM dbo.WW_RMInventory WHERE lotsn = @Scansn AND IsCancel = 0
	




	END



	if not EXISTS(select 1 from #isslotsn)
	begin
	     SELECT  '' AS scansn;
         SET @I_ReturnMessage = 'ServerMessage:找不到相应的记录!';
		 SET @I_ExceptionFieldName ='ScanSN'
         RETURN -1; 
	END
	
	--add by LZH 2023.08.09 PCB物料超期管控
	DECLARE @PCBLotSN VARCHAR(50);
	DECLARE @DC CHAR(4);

	IF EXISTS (
		SELECT 1
		FROM #isslotsn a
		INNER JOIN dbo.Product b ON a.productid = b.ProductId
		WHERE LEFT(b.prdname, 4) IN ('303','S303', 'N303', 'K303', 'KG303'
		)
		AND  b.prdname NOT IN ('S2036600V912','S30520603027','S321DGZX0101'
		,'S321DGZX0111','S303L1AE8072','S307747R1HF1','S321LP1AE801','S303L1AE8072') -- 客户同意特殊放行
		AND dbo.DiffWeek(CAST(dbo.datetoweek(a.DC) AS CHAR(4))) > 12
	)
	BEGIN
		SELECT @PCBLotSN = a.LotSN, @DC = CAST(dbo.datetoweek(a.DC) AS CHAR(4))
		FROM #isslotsn a
		INNER JOIN dbo.Product b ON a.productid = b.ProductId
		WHERE LEFT(b.prdname, 4) IN ('303','S303', 'N303', 'K303', 'KG303','N314')
		and dbo.DiffWeek(CAST(dbo.datetoweek(a.DC) AS CHAR(4))) > 12;
	

		SELECT * FROM #isslotsn
		SELECT  '' AS scansn;
        SET @I_ReturnMessage = 'ServerMessage:批号' + @PCBLotSN + '已超过管控周期1，无法扫描！批次：' + @DC;
		SET @I_ExceptionFieldName ='ScanSN'
        RETURN -1; 
	END


	
	IF EXISTS (
		SELECT 1
		FROM #isslotsn a
		INNER JOIN dbo.ProductRoot b ON a.productid = b.DefaultProductId
		INNER JOIN dbo.ProductFamily c ON b.ProductFamilyId = c.ProductFamilyId
		INNER JOIN dbo.IQCReportSetup d ON c.ProductFamilyId = d.ProductFamilyid
		LEFT JOIN dbo.TypeCodeItem e ON e.TypeCodeItemeType=b.ProductName --关联放行物料 
		WHERE c.ProductFamilyName  NOT IN ( '303','314')
		AND dbo.DiffWeek(CAST(dbo.datetoweek(a.DC) AS CHAR(4))) > (d.overdue - 12)
		AND e.TypeCodeItemId IS NULL -- 非维护的特殊料 
	 -- 客户同意特殊放行
	)


	BEGIN		
		SELECT @PCBLotSN = a.LotSN, @DC = CAST(dbo.datetoweek(a.DC) AS CHAR(4))
		FROM #isslotsn a
		INNER JOIN dbo.ProductRoot b ON a.productid = b.DefaultProductId
		INNER JOIN dbo.ProductFamily c ON b.ProductFamilyId = c.ProductFamilyId
		INNER JOIN dbo.IQCReportSetup d ON c.ProductFamilyId = d.ProductFamilyid
		WHERE c.ProductFamilyName  NOT IN ( '303','314')
		AND dbo.DiffWeek(CAST(dbo.datetoweek(a.DC) AS CHAR(4))) > (d.overdue - 12)
	
		SELECT  '' AS scansn;
        SET @I_ReturnMessage = 'ServerMessage:批号' + @PCBLotSN + '已超过管控周期2，无法扫描！或者请更改有效期。批次：' + @DC;
		SET @I_ExceptionFieldName ='ScanSN'
        RETURN -1; 
	END
	

	--SELECT * FROM #isslotsn
	IF (SELECT COUNT(1) FROM #isslotsn) <=0
	BEGIN
        INSERT INTO #isslotsn (LotSN,boxsn,productid,lotqty, DC)
         SELECT a.lotsn,b.BoxSN,a.ProductId,a.lotqty, b.ProductionDateCode   
         FROM dbo.BrazilMatIssueSplitLot a
	     LEFT JOIN dbo.WW_RMInventory b ON b.LotSN = a.lotsn
	     WHERE a.lotsn = @Scansn AND a.IsCancel = 0
	END


	SELECT @pickinglistid = PickingListId FROM dbo.PickingList WHERE PickingListName =@PickingListName
    
	IF NOT EXISTS(SELECT TOP  1 1 FROM #isslotsn a
	      INNER JOIN dbo.PickingListItemLot b ON b.LotSN = a.lotsn)
	begin
	   PRINT 'aaaaa'

	   PRINT @PickingListName
	   PRINT @Scansn
	   PRINT @Operator
	   PRINT @Materialissuedid

       EXEC @return_value =dbo.PDA_BrazilMatOutStoragebyMo
          @I_ReturnMessage = @I_ReturnMessage OUTPUT, -- nvarchar(max)
          @I_OrBitUserId = @I_OrBitUserId , -- char(12)
          @I_OrBitUserName = @I_OrBitUserName , -- nvarchar(100)
          @MatIssueNo = @PickingListName,
          @InputSN = @Scansn,
          @Operator = @Operator,
		  @Materialissuedid = @Materialissuedid
	 PRINT 'ccc'
	 PRINT @I_ReturnMessage
	
	   IF @return_value = -1 
	   BEGIN
         SET @I_ReturnMessage = @I_ReturnMessage;
	     SET @I_ExceptionFieldName ='ScanSN'
	     RETURN -1
	   END
	END
    ELSE
    BEGIN
    PRINT 'cccc'
	   SELECT TOP 1  @OldPickinglistitemid  = a.PickingListItemId   FROM dbo.PickingListItemLot a
	      INNER JOIN  #isslotsn b ON b.lotsn = a.LotSN
	   SELECT  TOP 1 @OldPickinglistid = PickingListId FROM dbo.PickingListItem WITH(NOLOCK)  WHERE PickingListItemId = @OldPickinglistitemid
	   UPDATE dbo.PickingListItemLot SET PickingListType ='BR' WHERE PickingListItemId = @OldPickinglistitemid
	   UPDATE dbo.PickingList SET PickingListType = 'BR',PickingListName =@PickingListName  WHERE PickingListId = @OldPickinglistid 
	end

	PRINT '333'
	UPDATE  a SET a.lotqty = b.lotqty FROM  #isslotsn  a
	     INNER JOIN dbo.BrazilMatIssueSplitLot b ON b.lotsn = a.lotsn 	      
      
		DELETE a FROM #isslotsn a
	    INNER JOIN dbo.BrazilMatIssueSplitLot b ON b.lotsn = a.lotsn AND b.IsCancel = 1
    
    --SELECT * FROM #isslotsn
	IF EXISTS(SELECT TOP 1 1 FROM #isslotsn a
	           INNER JOIN dbo.CKDPacking b ON b.lotsn = a.lotsn)
	BEGIN
	    SELECT TOP 1 @CKDBoxSN = b.CKDBoxSN FROM #isslotsn a
	           INNER JOIN dbo.CKDPacking b ON b.lotsn = a.lotsn
		SELECT @scanqty = COUNT(1) FROM dbo.CKDPacking  WHERE CKDBoxSN = @CKDBoxSN
		SELECT '' AS Scansn,@scanqty AS scanqty
        SET @I_ReturnMessage = 'ServerMessage:批号中已装在['+ RTRIM(@CKDBoxSN)+']中，不能重复包装！';
        SET @I_ExceptionFieldName = 'ScanSn';
        RETURN -1;

	END

	IF (SELECT COUNT(1) FROM #isslotsn) <=0
	BEGIN
	    SELECT @scanqty = COUNT(1) FROM dbo.CKDPacking  WHERE CKDBoxSN = @CKDBoxSN
		SELECT '' AS Scansn,@scanqty AS scanqty
        SET @I_ReturnMessage = 'ServerMessage：批号：'+ @Scansn+'，没有找到记录@！';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
	end

	
	--SELECT * FROM dbo.PickingListItemLot WHERE lotsn ='RDMLDCA000309418'
	--SELECT * FROM dbo.PickingListItem WHERE PickingListItemId ='PKLI0001WSZ2'
	--SELECT * FROM dbo.PickingList WHERE PickingListId ='PKL100005HWF'

	--更新出库ID
	 UPDATE  a SET a.Pickinglistitemid = b.PickingListItemId  FROM  #isslotsn a
	    INNER JOIN dbo.PickingListItemLot b ON b.LotSN = a.lotsn  
		INNER JOIN dbo.PickingListItem c ON c.PickingListItemId = b.PickingListItemId
		INNER JOIN dbo.PickingList d ON d.PickingListId = c.PickingListId AND d.PickingListType IN('BR','R')
		 AND d.PickingListName = @PickingListName


	--更新拆分的数记录
	UPDATE a SET a.Pickinglistitemid = b.BrazilMatIssueSplitLotid  FROM  #isslotsn a
	    INNER JOIN dbo.BrazilMatIssueSplitLot b  ON b.LotSN = a.lotsn   AND b.IsCancel = 0
		


	
	IF NOT EXISTS(SELECT 1 FROM #isslotsn)
	BEGIN
        SELECT '' AS ScanSn
        SET @I_ReturnMessage = 'ServerMessage:没有找到出库的批次号';
        SET @I_ExceptionFieldName = 'ScanSn';
        RETURN -1;
	END


	--SELECT * FROM dbo.PickingListItemLot WHERE lotsn ='RDJH030000102308'
	DELETE #isslotsn WHERE ISNULL(Pickinglistitemid,'') = ''

--	DELETE FROM #isslotsn WHERE lotqty <= 0
	

	IF (SELECT COUNT(1) FROM #isslotsn) <=0
	BEGIN
	     SELECT @scanqty = COUNT(1) FROM dbo.CKDPacking  WHERE CKDBoxSN = @CKDBoxSN
		SELECT '' AS Scansn,@scanqty AS scanqty
        SET @I_ReturnMessage = 'ServerMessage：批号：'+ @Scansn+'，没有找到记录！';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
	end

		UPDATE a SET PickingListid =b.PickingListId,pickinglistName=c.PickingListName  FROM #isslotsn a
		   INNER JOIN dbo.PickingListitem b WITH(NOLOCK) ON b.PickingListItemId = a.Pickinglistitemid
		 INNER JOIN dbo.PickingList c WITH(NOLOCK) ON c.PickingListId = b.PickingListId AND c.PickingListName = @PickingListName

	   IF EXISTS(SELECT TOP 1 1 FROM  #isslotsn WHERE ISNULL(PickingListid,'') ='')
	   BEGIN
			SET @I_ReturnMessage = 'ServerMessage:批次中没有找到已扫描出库的记录';
			SET @I_ExceptionFieldName = 'ScanSn';
			RETURN -1;
	   end
	   IF EXISTS(SELECT TOP 1 1 FROM #isslotsn a 
				 INNER JOIN dbo.PickingList b ON b.PickingListId = a.PickingListid AND b.PickingListName = a.pickinglistName WHERE b.PickingListName IS null)
	   BEGIN
	      SELECT @scanqty = COUNT(1) FROM dbo.CKDPacking  WHERE CKDBoxSN = @CKDBoxSN
		   SELECT '' AS Scansn,@scanqty AS scanqty
		   SET @I_ReturnMessage = 'ServerMessage:批次中没有找到已扫描出库的记录';
			SET @I_ExceptionFieldName = 'ScanSn';
			RETURN -1;

	   end
    IF EXISTS(SELECT TOP 1 1 FROM #isslotsn a 
             inner JOIN dbo.CKDPacking b ON b.LotSN = a.lotsn )
   BEGIN
       SET @I_ReturnMessage = 'ServerMessage:批号：'+ RTRIM(@scansn)+'已扫描过，不能重复扫';
        SET @I_ExceptionFieldName = 'ScanSn';
        RETURN -1;

   end
   
   PRINT '222'
    IF NOT EXISTS(SELECT 1 FROM #isslotsn)
	BEGIN
	    SELECT @scanqty = COUNT(1) FROM dbo.CKDPacking  WHERE CKDBoxSN = @CKDBoxSN
		SELECT '' AS Scansn,@scanqty AS scanqty
        SELECT  '' AS LotSN, '' AS CKDBoxSN, '' AS MOReqQty, '' AS LotQty, '' AS ProductName;
        SET @I_ReturnMessage = 'ServerMessage: 批号没有出库，请先出库该批号';
        SET @I_ExceptionFieldName = 'ScanSn';
        RETURN -1;
	END

	--- 保存出库记录
	DECLARE @lotsn TABLE(id INT IDENTITY(1,1), lotsn VARCHAR(30),objectid VARCHAR(12))
	--生成ID
	DECLARE @idobject TABLE(id INT ,objectid VARCHAR(12))

	INSERT INTO @lotsn (lotsn)
	    SELECT DISTINCT lotsn FROM #isslotsn
    SELECT @i = COUNT(1) FROM @lotsn
	 
	 -- 生成KEY
	INSERT INTO @idobject (id,objectid)
	  EXEC dbo.SysGetObjectPKIdBatch @ObjectId='',  
	      @ObjectName=N'CKDPacking',  
	      @RowCount=@i  

	UPDATE a SET a.objectid = b.objectid   FROM @lotsn a
	    INNER JOIN @idobject b ON b.id = a.id 

	 UPDATE a SET a.objectid = b.objectid FROM #isslotsn a
	     INNER JOIN @lotsn b ON b.lotsn = a.lotsn 

	 SET @InBoxQty =0       
      SELECT @InBoxQty = SUM(lotqty) FROM dbo.CKDPacking WITH(NOLOCK) WHERE CKDBoxSN = @CKDBoxSN 
	UPDATE dbo.CKDPackingBox SET lotqty = @InBoxQty,@CKDPackingBoxid = CKDPackingBoxId WHERE boxsn = @CKDBoxSN
	
	--UPDATE  #isslotsn SET boxsn = lotsn WHERE boxsn IS null

	--ALTER TABLE CKDPacking ADD ScanSn VARCHAR(50) DEFAULT ''
	
	INSERT INTO dbo.CKDPacking (CKDPackingId,CKDBoxSN,MBoxSN,BrazilMatIssuedId,LotId,LotSN,
	                             ProductID,LotQty,CreateDate,CKDPackingBoxID,scansn)
	  SELECT a.objectid,@CKDBoxSN,ISNULL(a.boxsn,''),@BrazilMatIssueid,'',a.lotsn,a.productid,a.lotqty,GETDATE(),@CKDPackingBoxId,@Scansn  
	  
	    FROM #isslotsn a

	 
	UPDATE a SET a.usedqty = a.LotQty,a.CKDPackingBoxID= @CKDPackingBoxid FROM  dbo.PickingListItemLot a
	      INNER JOIN #isslotsn b ON b.lotsn = a.LotSN AND a.UsedQty = 0
    
	 
	UPDATE a SET a.useqty = a.LotQty,a.CKDPackingBoxID= @CKDPackingBoxid FROM  dbo.BrazilMatIssueSplitLot a
	      INNER JOIN #isslotsn b ON b.lotsn = a.LotSN AND a.UseQty = 0 AND a.IsCancel = 0
	---ALTER TABLE dbo.PickingListItemLot ADD CKDPackingBoxID VARCHAR(12)

	UPDATE a SET a.IsIssueToPickingList = 1    FROM dbo.WW_RMInventory a
	    INNER JOIN #isslotsn b ON b.lotsn = a.lotsn

	---SELECT * FROM dbo.PickingListItemLot

	-- 如果扫描的是提交确认
	
    
	SELECT @scanqty = COUNT(1) FROM dbo.CKDPacking  WHERE CKDBoxSN = @CKDBoxSN

	SELECT TOP 1 '' AS ScanSn,@ScanQty AS ScanQty, DC FROM #isslotsn
    SET @I_ExceptionFieldName = 'ScanSn';
    SET @I_ReturnMessage = 'ServerMessage: 请扫描下一个物料!';
   
    DROP TABLE #isslotsn;

    RETURN 0;	
	
END;

--dbo.PickingListItemLot WHERE lotsn ='RJWY000000038367'
--SELECT * FROM dbo.PickingListitem WHERE PickingListItemId ='PKLI00018YOM'
--SELECT * FROM dbo.PickingList WHERE PickingListId ='PKL100002ENX'
--SELECT * FROM dbo.WW_RMInventory WHERE LotSN ='RDMLDCA000309418'

--SELECT * FROM BrazilMatIssueSplitLot WHERE CreateDate >='2020-08-10'

