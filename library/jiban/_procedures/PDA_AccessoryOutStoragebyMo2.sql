
-- =============================================
-- Author:		<lixian>
-- Create Date: <2021.12.12>
-- Description:	辅料出库
-- moidy in 2022-02-15  by mhy 增加了寄存仓分配，条码工单分配的功能
-- =============================================
/*

	优先出库 寄存仓的库存
	多的需要最后回写寄存仓



DECLARE @I_ReturnMessage NVARCHAR(MAX)

EXEC dbo.[PDA_AccessoryOutStoragebyMo2]
    @I_ReturnMessage = @I_ReturnMessage OUTPUT, -- nvarchar(max)
    @I_ExceptionFieldName = N'' , -- nvarchar(100)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKid = '' , -- char(12)
    @I_ParentPKId = '' , -- char(12)
    @I_Parameter = N'' , -- nvarchar(max)
    @AccessoryIssueName = 'TVFL2021121400003' , -- varchar(50)
    @InputSN = N'RAFYXZX0000005151' , -- nvarchar(50)
    @Operator = N'2000008' , -- nvarchar(10)
    @WareHouseName = '3019', -- varchar(20)
	@ProductName='601DBD00002'
	SELECT @I_ReturnMessage 

*/



CREATE   PROCEDURE [dbo].[PDA_AccessoryOutStoragebyMo2]
    @I_Sender NVARCHAR(200) = '', --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT, --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1',				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '',		--插件命令
    @I_OrBitUserId CHAR(12) = '',			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '',	--用户名
    @I_ResourceId CHAR(12) = '',			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '',	--资源名
    @I_PKid CHAR(12) = '',				--主键
    @I_ParentPKId CHAR(12) = '',			--父级主键
    @I_Parameter NVARCHAR(MAX) = '',  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @AccessoryIssueName VARCHAR(50) = '',		-- 发料计划单
    @InputSN NVARCHAR(50) = '',           --最小包/外箱 SN
    @Operator NVARCHAR(10) = '', -- 工号
    @WareHouseName VARCHAR(20) = '',
    @AccessoryIssueID VARCHAR(12) = '',
    @SiteId VARCHAR(12) = '', -------场地
    @ProductName NVARCHAR(50) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
    DECLARE @CharEnter VARCHAR(10)= '';
    DECLARE @MOId VARCHAR(20)= '';
    DECLARE @PickingListId VARCHAR(20);
    DECLARE @MLotStatus CHAR(1)= '';
    DECLARE @MLotQty NUMERIC(18, 4)= 0;
    DECLARE @TotalLotQty FLOAT= 0;
    DECLARE @LotProductId VARCHAR(20)= '';
    DECLARE @LotProductName VARCHAR(50);
    DECLARE @ProductFIFO CHAR(1)= '';                      --是否先进先出
    DECLARE @ProductionDateCode VARCHAR(50)= '';
    DECLARE @MinProductionDateCode VARCHAR(50)= '';
    DECLARE @IsExists BIT= 0;
    DECLARE @WW_RMInventoryID VARCHAR(20)= '';
    DECLARE @MLotId VARCHAR(20)= '';
    DECLARE @MLotSN VARCHAR(50)= '';
    DECLARE @PickingListItemId VARCHAR(20);
    DECLARE @TotalIssue DECIMAL(18, 4)= 0;
    DECLARE @PickigListType CHAR(10)= '';              --发料类别 外箱发料 B、小包发料 R
    DECLARE @FirstBoxSN NVARCHAR(50)= N'';
    DECLARE @FirstLotSN NVARCHAR(50);
    DECLARE @PickingListName VARCHAR(100)= '';
    DECLARE @PickingListItemLotId VARCHAR(20)= '';
    DECLARE @DivisionID VARCHAR(20)= '';
    DECLARE @MinTotalRequired DECIMAL(18, 4)= 0;
    DECLARE @MaxTotalRequired DECIMAL(18, 4)= 0;
    DECLARE @Overdue INT = 0;
    DECLARE @ItemSeq INT= 0;
    DECLARE @ItemSeqStr VARCHAR(20)= '';
    DECLARE @MinSeq INT= 0;
    DECLARE @MaxSeq INT= 0;
    DECLARE @PersonInfID VARCHAR(20);
    DECLARE @RMLotSN VARCHAR(5000)= '';
    DECLARE @MobileObjectName VARCHAR(50);
    DECLARE @LocalWareHouse VARCHAR(30)= '';
    DECLARE @IsSafeStock INT= 0;
    DECLARE @GoodsStockId VARCHAR(20)= '';
    DECLARE @GoodsMoveRecordId VARCHAR(20)= '';
    DECLARE @CurrQty NUMERIC(18, 4)= 0;
    DECLARE @TotalScanQty NUMERIC(18, 4)= 0;
    DECLARE @MinPackQty NUMERIC(18, 4)= 0;
    DECLARE @SafeStockQty NUMERIC(18, 4)= 0;
    DECLARE @CustomerId VARCHAR(20)= '';
    DECLARE @PickingListIdSeq INT= 0; 
    DECLARE @PickingListNamePre VARCHAR(50)= ''; 
    DECLARE @ExistsPickingListName VARCHAR(100)= ''; 
    DECLARE @PickingListStates VARCHAR(20)= '';
    DECLARE @MaxNeedQty NUMERIC(18, 4)= 0;
    DECLARE @TranQty NUMERIC(18, 4)= 0;
    DECLARE @PickListSeq VARCHAR(20)= '';
    DECLARE @CreateDate DATETIME= '';
    DECLARE @FactoryId VARCHAR(20)= '';
    DECLARE @FromLGORT VARCHAR(20)= '';
    DECLARE @MoveToWHS VARCHAR(20)= '';
    DECLARE @OrigalQty DECIMAL(18, 4)= 0;
    DECLARE @moitemid VARCHAR(12)= '';
    DECLARE @Mofixqty DECIMAL(18, 4)= 0;
    DECLARE @Productid VARCHAR(12)= '';
	DECLARE @DepositType  CHAR(2)='1';  --0  赠送   1 寄存
	DECLARE @UOMId  CHAR(12)='';
	DECLARE @WorkcenterId VARCHAR(50)= '';
	
	--DECLARE @AccessoryIssueID VARCHAR(12)=''
	
    SET @CharEnter = CHAR(13) + CHAR(10);

    SET @MobileObjectName = 'BrazilMatOutStorage'; --原材料出库	
    SET @I_ExceptionFieldName = 'InputSN';
    SET @PickigListType = 'FL';  --  辅料发料

	--转换大写
    SET @InputSN = UPPER(LTRIM(RTRIM(@InputSN)));
	
	-- 扫描批号表     
    CREATE TABLE #TempScanTable ( ID INT IDENTITY(1, 1),   --自增
                                  ItemID INT DEFAULT 0,
                                  WWId VARCHAR(20),
                                  ScanType VARCHAR(10),  -- B 箱号 ，  P 箱号， S 单个产品
                                  LotId VARCHAR(20),
                                  LotSN VARCHAR(100),
                                  ProductId VARCHAR(20),
                                  ScanBoxSN VARCHAR(50),
                                  ScanLotSN VARCHAR(50),
                                  LotQty DECIMAL(18, 4),
                                  WorkcenterId VARCHAR(20),
                                  LocationId VARCHAR(20),
                                  IsIssued INT,
                                  IsIssueToPickingList INT,
                                  IsCancel INT,
                                  FromWHS VARCHAR(20) DEFAULT '',
                                  MoveToWHS VARCHAR(20) DEFAULT '',
                                  Origalqty DECIMAL(18, 4) DEFAULT 0 );

    CREATE TABLE #TempMOItemUpdate ( [PID] INT DEFAULT 0,
                                     [MOId] CHAR(12),
                                     [ProductId] CHAR(12),
                                     [ItemQtyRequired] NUMERIC(18, 4),
                                     [ItemQtyIssued] NUMERIC(18, 4),
                                     [NeedQty] NUMERIC(18, 4),
                                     [OrderQty] NUMERIC(18, 4),
                                     [TranQty] NUMERIC(18, 4) );

    CREATE TABLE #TempMOScanList ( Seq INT IDENTITY(1, 1),
                                   MOId VARCHAR(20),
                                   ProductId VARCHAR(20),
                                   ItemQtyRequired NUMERIC(18, 4) DEFAULT 0,
                                   CurrStockQty NUMERIC(18, 4) DEFAULT 0,
                                   MinPackQty NUMERIC(18, 4) DEFAULT 0,
                                   SafeStockQty NUMERIC(18, 4) DEFAULT 0,
                                   MinNeededQty NUMERIC(18, 4) DEFAULT 0,
                                   MaxNeededQty NUMERIC(18, 4) DEFAULT 0,
                                   IssueQty NUMERIC(18, 4) DEFAULT 0,
                                   NeedQty NUMERIC(18, 4) DEFAULT 0,
                                   TranedQty NUMERIC(18, 4) DEFAULT 0,
                                   TranQty NUMERIC(18, 4) DEFAULT 0,
                                   PackingQty INT DEFAULT 0 );

    CREATE TABLE #TempMOPickList ( MOId VARCHAR(20),
                                   ProductId VARCHAR(20),
                                   IssueQty NUMERIC(18, 4) DEFAULT 0,
                                   MOIssueQty NUMERIC(18, 4) DEFAULT 0 );

    CREATE TABLE #TempItemLot ( Seq INT,
                                MOId VARCHAR(20),
                                ItemQtyRequired NUMERIC(18, 4) DEFAULT 0,
                                ProductId VARCHAR(20),
                                TranQty NUMERIC(18, 4) );
		   
    CREATE TABLE #TempMOId ( MOId VARCHAR(20) );

    IF ISNULL(@AccessoryIssueID, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:找不到请输入发料单号ID!' + @CharEnter; 
            SET @I_ExceptionFieldName = 'AccessoryIssueName';
            RETURN -1;
        END;
    /*IF ISNULL(@SiteId, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:发料场地不能为空!' + @CharEnter; 
            SET @I_ExceptionFieldName = 'AccessoryIssueName';
            RETURN -1;
        END;*/

    IF @I_Sender = 'AccessoryOutStorageList'
        BEGIN			
			
            SELECT  MatType
            INTO    #TempLiXianMatType
            FROM    dbo.IQCMatType
            WHERE   ISNULL(IsAccessories, '') = 1;

            SELECT  b.ProductId,
                    d.ProductName,
                    SUM(e.ItemQtyRequired) AS 需求数量,
                    SUM(e.ItemQtyIssued) AS 已发数量,
					s.CustomerId
            INTO    #WW_AccessoryDeposit
            FROM    #TempLiXianMatType p
                    LEFT JOIN dbo.ProductRoot d ON d.ProductName LIKE p.MatType
                                                   + '%'
                    LEFT JOIN dbo.Product b ON b.ProductRootId = d.ProductRootId
                    LEFT JOIN dbo.MOItem e ON e.ProductId = b.ProductId
                                              AND ISNULL(e.DeleteFlag, '') = ''
                    LEFT JOIN dbo.AccessoryIssueItem k ON k.MOId = e.MOId
                    LEFT JOIN dbo.AccessoryIssue s ON s.AccessoryIssueId = k.AccessoryIssueId
            WHERE   s.AccessoryIssueName = @AccessoryIssueName --'TVFL2021120600001'		
            GROUP BY b.ProductId,
                    d.ProductName,
					s.CustomerId;
		
            SELECT  a.ProductName,
                    a.需求数量,
                    a.已发数量,
                    SUM(b.Qty) AS 寄存仓数量
            FROM    #WW_AccessoryDeposit a
                    INNER JOIN dbo.WW_AccessoryDeposit b ON b.ProductId = a.ProductId  AND a.CustomerId=b.CustomerId
                                                   --AND b.SiteId = @SiteId
                                                   AND ISNULL(b.Qty, 0) > 0
            GROUP BY a.ProductName,
                    a.需求数量,
                    a.已发数量;
        
	
            SELECT  AccessoryIssueId,
                    Siteid
            FROM    AccessoryIssue
            WHERE   AccessoryIssueName = @AccessoryIssueName;

            DROP TABLE #WW_AccessoryDeposit;
            DROP TABLE #TempLiXianMatType;
            RETURN 0;
        END;
	
	
	-- 如果寄存仓中还存在寄存仓则先分配寄存仓数量

    IF EXISTS ( SELECT TOP 1
                        1
                FROM    dbo.PersonInfo WITH ( NOLOCK )
                WHERE   PersonNumber = @InputSN )
        BEGIN
            SELECT  @InputSN AS Operator,
                    '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:请扫描料号条码';
            SET @I_ExceptionFieldName = 'InputSN';
            RETURN 0;
        END;

	
    IF ISNULL(@ProductName, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:辅料料号不能为空';
            SET @I_ExceptionFieldName = 'Productname';
            RETURN -1;
        END;
    SET @LotProductId = '';
    SELECT TOP 1
            @LotProductId = ProductId,
            @TotalScanQty = SUM(LotQty),
			@WorkcenterId = MAX(WorkcenterId)
    FROM    dbo.WW_RMInventory
    WHERE   LotSN = @InputSN
            OR BoxSN = @InputSN
            AND IsIssueToPickingList = 0
            AND IsCancel = 0
    GROUP BY ProductId;
    IF ISNULL(@LotProductId, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:辅料料号不在库存中';
            SET @I_ExceptionFieldName = 'Productname';
            RETURN -1;
        END;

    
	--统计工单用量
    SELECT  c.ProductName,
            b.ProductId,
            CAST(0 AS BIT) AS flag,
            CAST(0 AS DECIMAL(18, 4)) AS Depositqty,
            SUM(ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued, 0)) AS ItemQtyRequired,
			t.CustomerId
    INTO    #MoissPrd
    FROM    AccessoryIssue t
			INNER JOIN dbo.AccessoryIssueItem a  ON a.AccessoryIssueId=t.AccessoryIssueId
            INNER JOIN MOItem b WITH ( NOLOCK ) ON b.MOId = a.MOId
                                                   AND ISNULL(b.DeleteFlag, '') = ''
            INNER JOIN dbo.ProductRoot c ON c.DefaultProductId = b.ProductId			
    WHERE   a.AccessoryIssueId = @AccessoryIssueID
    GROUP BY c.ProductName,
            b.ProductId,
			t.CustomerId;

    UPDATE  a
    SET     a.flag = 1
    FROM    #MoissPrd a
            INNER JOIN dbo.IQCMatType b ON ISNULL(b.IsAccessories, '') = 1
    WHERE   LEFT(a.ProductName, LEN(b.MatType)) = b.MatType; 

    DELETE  #MoissPrd
    WHERE   flag = 0;
		
 
    SELECT  @Productid = DefaultProductId,@UOMId=b.UsageUOMId
    FROM    dbo.ProductRoot a 
	INNER JOIN product b ON b.prdname=a.ProductName
    WHERE   ProductName = @ProductName;
    IF ISNULL(@InputSN, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请扫描辅料条码';
            SET @I_ExceptionFieldName = 'Productname';
            RETURN -1;
        END;	
	-- 1.4 换工单操作。
    IF ISNULL(@InputSN, '') = '...'
        BEGIN
            SELECT  '' AS InputSN,
                    '' AS Productname,
                    '' AS MatIssueNo;
            SET @I_ReturnMessage = 'ServerMessage:换料成功，请扫描另外的料号条码!'
                + @CharEnter; 
            SET @I_ExceptionFieldName = 'InputSN';
            RETURN 0;
        END;

    IF ISNULL(@DivisionID, '') = ''
        BEGIN
            SELECT  @DivisionID = DivisionId
            FROM    SysUser
            WHERE   UserId = @I_OrBitUserId;
        END;	 

	
    IF LEFT(@InputSN, 1) NOT IN ( 'R', 'B' )
        BEGIN
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:请扫描有效的小包/箱号条码!' + @CharEnter;
            RETURN -1;
        END;      
		
		
	 
    /*IF ISNULL(@SiteId, '') = ''
        BEGIN
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:请选择场地楼层!' + @CharEnter;
            RETURN -1;
        END;*/
	  


    --END; -- 参数检查结束
	-- 1. 基础参数检查

		-- 1.1 首先需要输入放料单号

    IF ISNULL(@AccessoryIssueName, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请输入发料单号!' + @CharEnter; 
            SET @I_ExceptionFieldName = 'AccessoryIssueName';
            RETURN -1;
        END;
    IF ISNULL(@AccessoryIssueID, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:没有发料单号ID!' + @CharEnter; 
            SET @I_ExceptionFieldName = 'AccessoryIssueName';
            RETURN -1;
        END;
		-- 1.2 输入操作员工号
    IF ISNULL(@Operator, '') = ''
        BEGIN
            SET @DivisionID = '';
            SELECT  @DivisionID = DivisionId,
                    @PersonInfID = PersonInfoId
            FROM    PersonInfo(NOLOCK)
            WHERE   PersonNumber = @InputSN
                    AND IsActivity = 1;
            IF ISNULL(@PersonInfID, '') <> ''
                BEGIN
                    IF @DivisionID NOT IN ( 'DIV10000000K', 'DIV10000000T' )
                        BEGIN
                            SET @I_ReturnMessage = 'ServerMessage: +['
                                + @Operator + '] 非仓管人员请定义人员，不能行出库!';
                            RETURN -1;
                        END;

                    SELECT  @InputSN AS Operator,
                            '' AS InputSN;
                    SET @I_ReturnMessage = 'ServerMessage:请扫描出库箱号号或箱号!';
                    SET @I_ExceptionFieldName = 'InputSN';
                    RETURN 0;
                END; 
            ELSE
                BEGIN
                    SELECT  '' AS InputSN;
                    SET @I_ReturnMessage = 'ServerMessage:请输入有效的工号!'
                        + @CharEnter; 
                    SET @I_ExceptionFieldName = 'InputSN';
                    RETURN -1;
                END;
        END; 

    IF LEFT(@InputSN, 1) = 'B'
        INSERT  INTO #TempScanTable
                ( ItemID,
                  WWId,
                  ScanType,
                  LotId,
                  LotSN,
                  ProductId,
                  ScanBoxSN,
                  ScanLotSN,
                  WorkcenterId,
                  LocationId,
                  IsIssued,
                  IsIssueToPickingList,
                  IsCancel,
                  LotQty,
                  Origalqty
                )
                SELECT  0 AS ItemID,
                        WWId,
                        'B',
                        ISNULL(LotId, '') AS LotId,
                        ISNULL(LotSN, '') AS LotSN,
                        a.ProductId,
                        ISNULL(BoxSN, '') BoxSN,
                        ISNULL(LotSN, '') LotSN,
                        ISNULL(WorkcenterId, '') WorkcenterId,
                        ISNULL(locationid, '') AS LocationId,
                        ISNULL(isissued, 0) AS IsIssue,
                        ISNULL(IsIssueToPickingList, 0) IsIssueToPickingList,
                        ISNULL(a.IsCancel, 0) IsCancel,
                        ISNULL(LotQty, 0) AS LotQty,
                        a.OriginalQty
                FROM    WW_RMInventory a ( NOLOCK )
                WHERE   BoxSN = @InputSN
                        AND a.IsCancel = 0
                        AND ISNULL(IsIssueToPickingList, 0) = 0;

    IF LEFT(@InputSN, 1) = 'R'
        INSERT  INTO #TempScanTable
                ( ItemID,
                  WWId,
                  ScanType,
                  LotId,
                  LotSN,
                  ProductId,
                  ScanBoxSN,
                  ScanLotSN,
                  WorkcenterId,
                  LocationId,
                  IsIssued,
                  IsIssueToPickingList,
                  IsCancel,
                  LotQty,
                  Origalqty
                )
                SELECT  0 AS ItemID,
                        WWId,
                        'R',
                        ISNULL(LotId, '') AS LotId,
                        ISNULL(LotSN, '') AS LotSN,
                        ProductId,
                        ISNULL(BoxSN, '') BoxSN,
                        ISNULL(LotSN, '') LotSN,
                        ISNULL(WorkcenterId, '') WorkcenterId,
                        ISNULL(locationid, '') AS LocationId,
                        ISNULL(isissued, 0) AS IsIssue,
                        ISNULL(IsIssueToPickingList, 0) IsIssueToPickingList,
                        ISNULL(IsCancel, 0) IsCancel,
                        ISNULL(LotQty, 0) AS LotQty,
                        OriginalQty
                FROM    WW_RMInventory(NOLOCK)
                WHERE   LotSN = @InputSN
                        AND IsCancel = 0
                        AND ISNULL(IsIssueToPickingList, 0) = 0;

    IF NOT EXISTS ( SELECT  *
                    FROM    #TempScanTable )
        BEGIN 
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:扫描的号码不在库存中!' + @CharEnter;
            RETURN -1;
        END; 
    IF NOT EXISTS ( SELECT TOP 1
                            1
                    FROM    #MoissPrd a
                            INNER JOIN ( SELECT ProductId,
                                                SUM(LotQty) qty
                                         FROM   #TempScanTable
                                         GROUP BY ProductId
                                       ) b ON b.ProductId = a.ProductId )
        BEGIN
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:备料单中不存在该扫描的料号！' + @CharEnter;
            RETURN -1;
        END; 
    IF EXISTS ( SELECT  ScanLotSN,
                        COUNT(*)
                FROM    #TempScanTable
                GROUP BY ScanLotSN
                HAVING  COUNT(*) > 1 )
        BEGIN
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:箱号号里有LotSN重复！' + @CharEnter;
            RETURN -1;
        END;

    SELECT  @LotProductId = '',            @MaxTotalRequired = 0,            @TotalIssue = 0,            @Overdue = 5200;
    
    SELECT  @LotProductId = MAX(ProductId),  @TotalLotQty = SUM(LotQty)
    FROM    #TempScanTable; 

    IF NOT EXISTS ( SELECT TOP 1
                            1
                    FROM    #MoissPrd
                    WHERE   ProductId = @LotProductId
                            AND ISNULL(#MoissPrd.ItemQtyRequired, 0) > 0 )
        BEGIN
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:备料单中没有这个料号的需求！' + @CharEnter;
            RETURN -1;
        END;

	--先生成发料单
    SET @PickingListName = @AccessoryIssueName;
    IF NOT EXISTS ( SELECT  *
                    FROM    PickingList a
                    WHERE   PickingListName like RTRIM(@PickingListName)+'%'
                            AND a.PickingListStates <> '50' )
        BEGIN
            IF EXISTS ( SELECT  *
                        FROM    PickingList a
                        WHERE   PickingListName LIKE @PickingListName + '%' )
                SET @PickingListName = RTRIM(@PickingListName) + '-'
                    + RIGHT(CONVERT(CHAR(8), GETDATE(), 112), 4);
              
            EXEC SysGetObjectPKId '', 'PickingList', @PickingListId OUTPUT;
            INSERT  INTO PickingList
                    ( PickingListId,
                      PickingListName,
                      PickingListSeq,
                      PickingListDescription,
                      PickingListType,
                      CreateUserId,
                      CreateDate,
                      Divisionid,PickingListStates
                    )
            VALUES  ( @PickingListId,
                      @PickingListName,
                      @PickListSeq,
                      '辅料出库',
                      @PickigListType,
                      @I_OrBitUserId,
                      GETDATE(),
                      @DivisionID,'10'
                    );
	
        END;
    ELSE
        BEGIN 
            SELECT  @PickingListId = a.PickingListId
            FROM    PickingList (NOLOCK) a
            WHERE   PickingListName = @PickingListName
                    AND a.PickingListStates <> '50';					
        END; 

    IF ISNULL(@PickingListId, '') = ''
        BEGIN
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:没有生成发料单，请检查！' + @CharEnter;
            RETURN -1;
        END;

    --客户信息
    SELECT  @CustomerId=CustomerId FROM dbo.AccessoryIssue  WHERE AccessoryIssueId=@AccessoryIssueId

    
	--- 先把寄存仓的先出
    IF EXISTS ( SELECT TOP 1
                        1
                FROM    dbo.WW_AccessoryDeposit
                WHERE   ProductId = @LotProductId
						AND CustomerId=@CustomerId
                        --AND SiteId = @SiteId
                        AND ISNULL(Qty, 0) > 0 )
        BEGIN	  
		
	   --- 统计寄存仓的数量

            SELECT  @CurrQty = SUM(ISNULL(Qty, 0))
            FROM    dbo.WW_AccessoryDeposit
            WHERE   ProductId = @LotProductId
					AND CustomerId=@CustomerId
                    --AND SiteId = @SiteId
                    AND ISNULL(Qty, 0) > 0;
     

          ---先找可分配的工单，优先分配数量大一寄存数量的
		
            SET @CurrQty = ISNULL(@CurrQty, 0);
            WHILE @CurrQty > 0
                BEGIN
				PRINT '1111111'
                    SELECT  @moitemid = '',@moid='',@Mofixqty=0,@MaxNeedQty =0
                    SELECT TOP 1
                            @moitemid = MOItemId, @MOId = b.MOId,@Mofixqty = @CurrQty,@MaxNeedQty =ISNULL(b.ItemQtyRequired,0)  FROM    AccessoryIssueItem a
                            INNER JOIN MOItem b ON b.MOId = a.MOId         AND b.ProductId = @LotProductId
                    WHERE   a.AccessoryIssueId = @AccessoryIssueID  AND ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued, 0) >= ISNULL(@CurrQty, 0) 
					    AND ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued, 0) >0;
                    IF ISNULL(@moitemid, '') = ''
                        BEGIN
                            SELECT TOP 1 @moitemid = MOItemId, @MOId = b.MOId, @Mofixqty = ISNULL(b.ItemQtyRequired, 0)  - ISNULL(b.ItemQtyIssued, 0),@MaxNeedQty =ISNULL(b.ItemQtyRequired,0)
                            FROM    AccessoryIssueItem a
                                    INNER JOIN MOItem b ON b.MOId = a.MOId
                                                           AND b.ProductId = @LotProductId
                            WHERE   a.AccessoryIssueId = @AccessoryIssueID   AND ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued, 0) > 0
							  AND ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued, 0) > 0;
                        END;
                    IF ISNULL(@moitemid, '') <> ''
                        BEGIN
                            SELECT  @ItemSeqStr = RIGHT('0000'+ CAST(COUNT(PickingListItemId) + 1 AS VARCHAR(20)), 4)
                            FROM    PickingListItem(NOLOCK)
                            WHERE   PickingListId = @PickingListId; 
						  PRINT @Mofixqty

                            EXEC SysGetObjectPKId '', 'PickingListItem',
                                @PickingListItemId OUTPUT;
                            INSERT  INTO PickingListItem
                                    ( PickingListItemId,
                                      MOId,MOItemTaskId,
                                      PickingListId,
                                      FactoryId,
                                      LGORT,
                                      MOItemId,
                                      ItemSequence,
                                      ProductId,
                                      QtyRequired,
                                      QtyIssued,
                                      CreateDate,
                                      MoveToLGORT,PickinglistStatus
                                    )
                            VALUES  ( @PickingListItemId,
                                      @MOId,@AccessoryIssueID,
                                      @PickingListId,
                                      @FactoryId,
                                      @WareHouseName,
                                      @moitemid,
                                      @ItemSeqStr,
                                      @LotProductId,
                                      @MaxNeedQty,
                                      @Mofixqty,
                                      GETDATE(),
                                      @MoveToWHS,'10'
                                    ); 	
                            EXEC SysGetObjectPKId '', 'PickingListItemLot',
                                @PickingListItemLotId OUTPUT;
                            INSERT  INTO PickingListItemLot
                                    ( PickingListItemLotId,
                                      PickingListItemId,
                                      StockOutDatetime,
                                      StockOutUserId,
                                      StockOutType,
                                      PickingListType,
                                      WorkcenterId,
                                      LotId,
                                      LotSN,
                                      LotQty,
                                      ProductId,
                                      WWId,
                                      Operatorname,
                                      Moid,StockOutName
                                    )
                            VALUES  ( @PickingListItemLotId,
                                      @PickingListItemId,
                                      GETDATE(),
                                      @I_OrBitUserId,
                                      '0',
                                      @PickigListType,
                                      '',
                                      '',
                                      @MLotSN,
                                      @Mofixqty,
                                      @LotProductId,
                                      @WW_RMInventoryID,
                                      @Operator,
                                      @MOId,'寄存仓分配'
                                    );

                            UPDATE  MOItem
                            SET     ItemQtyIssued = ISNULL(ItemQtyIssued, 0)  + ISNULL(@Mofixqty, 0)
                            WHERE   MOItemId = @moitemid;				  
	      
                            UPDATE  dbo.WW_AccessoryDeposit
                            SET     Qty = ISNULL(Qty, 0) - ISNULL(@Mofixqty, 0),
                                    @MLotSN = WW_AccessoryDepositId
                            WHERE   ProductId = @LotProductId AND CustomerId=@CustomerId AND  ISNULL(Qty, 0) > 0 -- AND SiteId = @SiteId  
                            SET @CurrQty = ISNULL(@CurrQty, 0) - ISNULL(@Mofixqty, 0);		                           
                        END;
                    ELSE
                        BREAK;

                END;	
        END;
	

    TRUNCATE TABLE #MoissPrd;
	-- 重新统计工单用量
    INSERT  INTO #MoissPrd
            ( ProductName,
              ProductId,
              flag,
              Depositqty,
              ItemQtyRequired
            )
            SELECT  c.ProductName,
                    b.ProductId,
                    CAST(0 AS BIT) AS flag,
                    CAST(0 AS DECIMAL(18, 4)) AS Depositqty,
                    SUM(ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued,
                                                              0)) AS ItemQtyRequired
            FROM    dbo.AccessoryIssueItem a
                    INNER JOIN MOItem b WITH ( NOLOCK ) ON b.MOId = a.MOId
                                                           AND ISNULL(b.DeleteFlag,
                                                              '') = ''
                    INNER JOIN dbo.ProductRoot c ON c.DefaultProductId = b.ProductId
            WHERE   AccessoryIssueId = @AccessoryIssueID
            GROUP BY c.ProductName,
                    b.ProductId;
    UPDATE  a
    SET     a.flag = 1
    FROM    #MoissPrd a
            INNER JOIN dbo.IQCMatType b ON ISNULL(b.IsAccessories, '') = 1
    WHERE   LEFT(a.ProductName, LEN(b.MatType)) = b.MatType; 

    DELETE  #MoissPrd
    WHERE   flag = 0;
    
    IF NOT EXISTS ( SELECT TOP 1
                            1
                    FROM    #MoissPrd a
                            INNER JOIN ( SELECT ProductId,
                                                SUM(LotQty) qty
                                         FROM   #TempScanTable
                                         GROUP BY ProductId
                                       ) b ON b.ProductId = a.ProductId
                    WHERE   a.ProductId = @LotProductId )
        BEGIN
            SELECT  '' AS InputSN;
            SET @I_ReturnMessage = 'ServerMessage:该料号已用寄存仓分配完成，无需发新料！'
                + @CharEnter;
            RETURN -1;
        END;

    SELECT  @LotProductId = MAX(ProductId),
            @TotalLotQty = SUM(LotQty)
    FROM    #TempScanTable; 

	--- 通过批号去分配工单
    DECLARE @lotqty DECIMAL(18, 4) = 0;
 

    SELECT  @MinPackQty = ISNULL(ItemQtyRequired, 0) - ISNULL(Depositqty, 0)
    FROM    #MoissPrd
    WHERE   ProductId = @LotProductId
            AND ISNULL(ItemQtyRequired, 0) >= ISNULL(Depositqty, 0);

    WHILE @MinPackQty > 0
        BEGIN
		PRINT '22222'
		PRINT @MinPackQty
            SELECT  @WW_RMInventoryID = '',
                    @Mofixqty = 0,
                    @lotqty = 0;
            SELECT TOP 1  @WW_RMInventoryID = WWId, @Mofixqty = @MinPackQty,@lotqty = LotQty
            FROM    #TempScanTable        WHERE   LotQty = @MinPackQty  AND ProductId = @LotProductId  AND ISNULL(LotQty, 0) > 0 AND IsIssueToPickingList =0;
			
			IF ISNULL(@WW_RMInventoryID, '') = ''
			  SELECT TOP 1  @WW_RMInventoryID = WWId, @Mofixqty = @MinPackQty,@lotqty = LotQty
                    FROM    #TempScanTable        WHERE   LotQty > @MinPackQty  AND ProductId = @LotProductId  AND ISNULL(LotQty, 0) > 0;
            IF ISNULL(@WW_RMInventoryID, '') = ''
                SELECT TOP 1 @WW_RMInventoryID = WWId,@Mofixqty = lotqty ,@lotqty = LotQty    FROM    #TempScanTable
                WHERE   LotQty < @MinPackQty AND ProductId = @LotProductId AND ISNULL(LotQty, 0) > 0 AND IsIssueToPickingList =0;
            IF ISNULL(@WW_RMInventoryID, '') <> ''
                BEGIN
                    IF ISNULL(@MinPackQty, 0) < ISNULL(@lotqty, 0)  --  转寄存仓
                        BEGIN
						    IF @DepositType='1'
							BEGIN
								IF NOT EXISTS ( SELECT TOP 1 1  FROM    dbo.WW_AccessoryDeposit    WHERE   ProductId = @LotProductId  AND CustomerId=@CustomerId )--AND SiteId = @SiteId )
                                BEGIN
                                    EXEC dbo.SysGetObjectPKId @ObjectId = '', -- char(12)
                                        @ObjectName = N'WW_AccessoryDeposit', -- nvarchar(100)
                                        @PKID = @I_PKid OUTPUT; -- char(12)
                                    INSERT  INTO dbo.WW_AccessoryDeposit
                                            ( WW_AccessoryDepositId,
                                              FactoryId,
                                              DivisionId,                                             
                                              ProductId,
                                              Qty,
                                              LastModifyDate,
                                              ModifyUserId,                                              
                                              ISonCang,  
                                             -- SiteId,
                                              CreateDate
                                            )
                                    VALUES  ( @I_PKid,
                                              @FactoryId,
                                              @DivisionID,                                              
                                              @LotProductId,
                                              ISNULL(@lotqty, 0) - ISNULL(@MinPackQty, 0),
                                              GETDATE(),
                                              @I_OrBitUserId,                                            
                                              0,    
                                             -- @SiteId,
                                              GETDATE()
                                            );
                                END;
                            ELSE
                                BEGIN
                                    UPDATE  dbo.WW_AccessoryDeposit
                                    SET     Qty = ISNULL(Qty, 0)
                                            + ISNULL(@lotqty, 0) - ISNULL(@MinPackQty, 0)
                                    WHERE   ProductId = @LotProductId AND CustomerId=@CustomerId
                                           -- AND SiteId = @SiteId;
                                END;
           
                        END;
						ELSE
						BEGIN

						----  插入SAP赠送数据 OverPicking   over picking
						-- 客户编码 工单号 料号 数量 UOM 移动代码 超领描述 SN 领料单号 工厂 仓位
						--OverPicking  

						SELECT TOP 1  @MOId=C.MOId FROM AccessoryIssue A
							LEFT JOIN dbo.AccessoryIssueItem  B ON A.AccessoryIssueID=B.AccessoryIssueId  
							LEFT JOIN MO C ON B.MOId=C.MOId
						WHERE A.AccessoryIssueName=@AccessoryIssueName AND C.ProductId=@Productid
						ORDER BY C.MOId

						    EXEC dbo.SysGetObjectPKId @ObjectId = '',
                                @ObjectName = N'OverPicking', -- nvarchar(100)
                                @PKID = @I_PKid OUTPUT; -- char(12)
							INSERT INTO dbo.OverPicking
							(
							    OverPickingId,
							    CustomerId,
							    MoId,
							    ProductId,
							    Qty,
							    UOMId,
							    MoveType,
							    OverPickingDesc,
							    LotSN,
							    PickingListName,
							    FactoryId,
							    WorkcenterId,
							    OverPickingStatus
							)
							VALUES
							(   @I_PKid,   -- OverPickingId - char(12)
							    @CustomerId,   -- CustomerId - char(12)
							    @MOId,  -- MOName - nvarchar(50)
							    @Productid,  -- ProductId - nvarchar(50)
							    ISNULL(@lotqty, 0) - ISNULL(@MinPackQty, 0), -- Qty - decimal(18, 4)
							    @UOMId,   -- UOMId - char(12)
							    'Z61',  -- MoveType - nvarchar(20)
							    '超发赠送',  -- OverPickingDesc - nvarchar(500)
							    @InputSN,  -- LotSN - nvarchar(50)
							    @PickingListName,   -- PickingListItemId - char(12)
							    @FactoryId,  -- FactoryName - nvarchar(50)
							    @WorkcenterId,  -- WorkcenterName - nvarchar(50)
							    '00'    -- OverPickingStatus - char(2)
							    )								
						END
						   ---更新库表的数量等于  扣除寄存的数量			 
                            EXEC dbo.SysGetObjectPKId @ObjectId = '',
                                @ObjectName = N'MLotAdjustRecord', -- nvarchar(100)
                                @PKID = @I_PKid OUTPUT; -- char(12)
                            INSERT  INTO dbo.MLotAdjustRecord
                                    ( MLotAdjustRecordId,
                                      LotId,
                                      LotSN,
                                      LotQty,
                                      AdjustQty,
                                      ResourceId,
                                      UserId,
                                      AdjustType,
                                      ActiveUserId,
                                      ActiveDate,
                                      CreateDate,
                                      RefMark
                                    )
                                    SELECT  @I_PKid,
                                            LotId,
                                            LotSN,
                                            LotQty,
                                            0 - @Mofixqty,
                                            @I_ResourceId,
                                            @I_OrBitUserId,
                                            'D',
                                            @I_OrBitUserId,
                                            GETDATE(),
                                            GETDATE(),
                                            @PickingListName
                                    FROM    dbo.WW_RMInventory
                                    WHERE   WWId = @WW_RMInventoryID;
                            UPDATE  dbo.WW_RMInventory
                            SET     LotQty = @Mofixqty
                            WHERE   WWId = @WW_RMInventoryID;
					END;
		   --生成SAP 出库记录
                    PRINT @Mofixqty
                    SET @MinPackQty = ISNULL(@MinPackQty, 0)- ISNULL(@Mofixqty, 0);
                    SET @CurrQty = ISNULL(@Mofixqty, 0);
                    WHILE @CurrQty > 0
                        BEGIN
                            SELECT  @moitemid = '', @Mofixqty = 0,@MaxNeedQty =0
                            SELECT TOP 1  @moitemid = MOItemId,  @MOId = b.MOId,  @Mofixqty = @CurrQty,@MaxNeedQty = b.ItemQtyRequired
                            FROM    AccessoryIssueItem a  INNER JOIN MOItem b ON b.MOId = a.MOId  AND b.ProductId = @LotProductId
                            WHERE   a.AccessoryIssueId = @AccessoryIssueID
                                    AND ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued, 0) >= ISNULL(@CurrQty,0);
                            IF ISNULL(@moitemid, '') = ''
                                BEGIN
                                    SELECT TOP 1  @moitemid = MOItemId,@MOId = b.MOId,@Mofixqty = ISNULL(b.ItemQtyRequired,0)- ISNULL(b.ItemQtyIssued, 0),@MaxNeedQty = b.ItemQtyRequired
                                    FROM    AccessoryIssueItem a
                                            INNER JOIN MOItem b ON b.MOId = a.MOId AND b.ProductId = @LotProductId WHERE   a.AccessoryIssueId = @AccessoryIssueID
                                            AND ISNULL(b.ItemQtyRequired, 0) - ISNULL(b.ItemQtyIssued, 0) >0;
                                END;
                            IF ISNULL(@moitemid, '') <> ''
                                BEGIN
                                    IF NOT EXISTS ( SELECT TOP 1  1 FROM    dbo.PickingListItem  WHERE   PickingListId = @PickingListId
                                                            AND ProductId = @LotProductId AND MOItemId = @moitemid AND PickinglistStatus = '10' )
                                        BEGIN
                                            SELECT  @ItemSeqStr = RIGHT('0000'
                                                              + CAST(COUNT(PickingListItemId)
                                                              + 1 AS VARCHAR(20)),
                                                              4)
                                            FROM    PickingListItem(NOLOCK)
                                            WHERE   PickingListId = @PickingListId; 
                                            EXEC SysGetObjectPKId '',
                                                'PickingListItem',
                                                @PickingListItemId OUTPUT;
                                            INSERT  INTO PickingListItem
                                                    ( PickingListItemId,
                                                      MOId,MOItemTaskId,
                                                      PickingListId,
                                                      FactoryId,
                                                      LGORT,
                                                      MOItemId,
                                                      ItemSequence,
                                                      ProductId,
                                                      QtyRequired,
                                                      QtyIssued,
                                                      CreateDate,
                                                      MoveToLGORT,PickinglistStatus
                                                    )
                                            VALUES  ( @PickingListItemId,
                                                      @MOId,@AccessoryIssueID,
                                                      @PickingListId,
                                                      @FactoryId,
                                                      @WareHouseName,
                                                      @moitemid,
                                                      @ItemSeqStr,
                                                      @LotProductId,
                                                      @MaxNeedQty,
                                                      @Mofixqty,
                                                      GETDATE(),
                                                      @MoveToWHS,'10'
                                                    ); 	
                                        END;
                                    ELSE
                                        BEGIN
                                            UPDATE  dbo.PickingListItem
                                            SET     @PickingListItemId = PickingListItemId,
                                                    QtyIssued = ISNULL(QtyIssued,0)+ ISNULL(@Mofixqty, 0)
                                            WHERE   PickingListId = @PickingListId
                                                    AND ProductId = @LotProductId
                                                    AND MOItemId = @moitemid
                                                    AND PickinglistStatus = '10';
                                        END;
              
                                    EXEC SysGetObjectPKId '',
                                        'PickingListItemLot',
                                        @PickingListItemLotId OUTPUT;
                                    INSERT  INTO PickingListItemLot
                                            ( PickingListItemLotId,
                                              PickingListItemId,
                                              StockOutDatetime,
                                              StockOutUserId,
                                              StockOutType,
                                              PickingListType,
                                              WorkcenterId,
                                              LotId,
                                              LotSN,
                                              LotQty,
                                              ProductId,
                                              WWId,
                                              Operatorname,
                                              Moid
                                            )
                                    SELECT TOP 1  @PickingListItemLotId,@PickingListItemId,GETDATE(),
                                              @I_OrBitUserId,'0',@PickigListType,'', '',
                                              lotsn,@Mofixqty,ProductId,@WW_RMInventoryID,@Operator, @MOId 
											  FROM dbo.WW_RMInventory WHERE wwid = @WW_RMInventoryID AND IsIssueToPickingList =0
                                    
                                    UPDATE  MOItem
                                    SET     ItemQtyIssued = ISNULL(ItemQtyIssued,0) + ISNULL(@Mofixqty, 0)
                                    WHERE   MOItemId = @moitemid;				  
	      									
                                    SET @CurrQty = ISNULL(@CurrQty, 0) - ISNULL(@Mofixqty, 0);		                           
                                END;
                            ELSE
                                BREAK;
                        END;	
						IF ISNULL(@CurrQty,0) = 0
						BEGIN
                            UPDATE  dbo.WW_RMInventory
                                    SET     IsIssueToPickingList = 1,
                                            remark = @PickingListName,
                                            isissued = 1,
                                            issuedoperator = @Operator
                                    WHERE   WWId = @WW_RMInventoryID;
							DELETE   #TempScanTable   WHERE wwid = @WW_RMInventoryID
						end
						ELSE
                        BEGIN
                           UPDATE  dbo.WW_RMInventory
                                    SET     OriginalQty = lotqty,lotqty = ISNULL(@CurrQty,0)
                                    WHERE   WWId = @WW_RMInventoryID;
							UPDATE  #TempScanTable SET lotqty = ISNULL(@CurrQty,0) WHERE wwid = @WW_RMInventoryID
						end
                END;
            ELSE
                BREAK;

        END;



    IF ISNULL(@MinPackQty, 0) > 0
        SET @I_ReturnMessage = 'ServerMessage：这料号还要出库'
            + RTRIM(CONVERT(CHAR, @MinPackQty)) + '数量，请继续扫描';
    ELSE
        SET @I_ReturnMessage = 'ServerMessage：这料号已出库完！';
	--返回界面数据
    SELECT  '' AS InputSN,
            @TotalScanQty AS MoIssuedQty,
            @MaxNeedQty AS MoRequiredQty;--, @MaxTotalRequired AS MoRequiredQty,
            --@LotProductName AS ProductName;
	
    RETURN 0;

END;


