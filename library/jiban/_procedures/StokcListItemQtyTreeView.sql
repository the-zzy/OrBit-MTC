
-- =============================================
-- Author:		<andraw>
-- Create date: <07  6 2016  6:25PM>
-- Description:	备料单备料明细统计
-- =============================================
CREATE PROCEDURE [dbo].[StokcListItemQtyTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN

	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    BEGIN TRY
	--获取登陆用户的工厂和部门
        DECLARE @UFactoryId CHAR(12)= '';
        DECLARE @UDivisionId CHAR(12)= '';
        DECLARE @ToWorkcenterId CHAR(12)= '';
        DECLARE @WorkcenterName NVARCHAR(50) = '';
        DECLARE @FactoryId CHAR(12) = '';
        DECLARE @IsAB BIT= 0;         --用于判断是否支持AB类物料
        DECLARE @ProductTypeAId CHAR(12)= '';
        DECLARE @ProductTypeBId CHAR(12)= '';
        DECLARE @ProductTypeABId CHAR(12)= '';
        DECLARE @Productallotid CHAR(12)= '';

        SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId
        FROM    SysUser(NOLOCK)
        WHERE   UserId = @I_OrBitUserId;

        SELECT TOP 1
                @ToWorkcenterId = StockList_MO.WorkcenterID
        FROM    StockList_MO
        INNER JOIN StockList ON StockList.StockListId = StockList_MO.StockListId
        WHERE   StockList.StockListId = @I_ParentPKId;

	
		--if (select left(Workcenter.WorkcenterName,1) from Workcenter where WorkcenterId=@ToWorkcenterId)!='S'
		--	return 0


        SELECT TOP 1
                @FactoryId = FactoryId
        FROM    StockList(NOLOCK)
        WHERE   StockListId = @I_ParentPKId;

        SELECT  @WorkcenterName = WorkcenterName
        FROM    Workcenter
        WHERE   WorkcenterId = @ToWorkcenterId;

        DECLARE @TempMO TABLE
            (
              MOId CHAR(12) ,
              ProductId CHAR(12) ,
              MOERPStatus NVARCHAR(20) ,
              CreateDate DATETIME
            );

        DECLARE @MOItem TABLE
            (
              MOItemId CHAR(12) ,
              MOId CHAR(12) ,
              LineSequence NVARCHAR(50) ,
              ProductId CHAR(12) ,
              WareHouseId CHAR(12) ,           --仓库Id
              ItemRequiredQty DECIMAL(18, 6) DEFAULT 0 ,
              ItemIssuedQty DECIMAL(18, 6) DEFAULT 0 ,
              WHPerson NVARCHAR(50) ,
              CreateDate DATETIME ,
              Lgort VARCHAR(10)
            );

	-- 发料单明细变量变
        DECLARE @MOItemSMT TABLE
            (
              Id INT IDENTITY(1, 1)
                     PRIMARY KEY ,
              MOItemId CHAR(12) ,
              LineSequence NVARCHAR(50) ,
              WareHouseId CHAR(12) ,           --仓库Id
              MOId CHAR(12) ,                  --工单Id
              ProductId CHAR(12) ,             --物料Id
              ItemRequiredQty DECIMAL(18, 6) , --工单明细需求量
              ItemIssuedQty DECIMAL(18, 6) ,   --工单明细已发放数量
              IsCompete BIT ,
              WHPerson NVARCHAR(50) ,
              CreateDate DATETIME ,
              SMTMountItemId CHAR(12) ,
              SLotNO NVARCHAR(50) , --料槽号
              SLotNORequesdQty DECIMAL(18, 6) DEFAULT 0 ,
              SLotNOIssueQty DECIMAL(18, 6) DEFAULT 0 ,
              IsOK BIT DEFAULT 0 ,
              Side VARCHAR(5)
            );

        DECLARE @MOItemTable TABLE
            (
              MOName NVARCHAR(50) ,
              MOItemId CHAR(12) ,
              LineSequence NVARCHAR(50) ,
              ProductTypeName NVARCHAR(50) ,
              ProductName NVARCHAR(50) ,
              ProductDescription NVARCHAR(200) ,
              ItemRequiredQty FLOAT ,
              ItemIssuedQty FLOAT ,
              [剩余数量] FLOAT ,
              LGORT NVARCHAR(50) ,
              WHPerson NVARCHAR(50) ,
              CreateDate DATETIME ,
              SLotNO NVARCHAR(50) ,
              SLotNORequesdQty FLOAT ,
              NeedRequestqty DECIMAL(18, 4) ,
              Allotqty DECIMAL(18, 4) ,
              Productid VARCHAR(12) ,
              side VARCHAR(5) ,
              SideCount VARCHAR(1)
            );

        DECLARE @EXPORT TABLE
            (
              [MOName] NVARCHAR(20) ,
              Moid VARCHAR(12) ,
              [MOItemId] CHAR(12) ,
              [LineSequence] NVARCHAR(20) ,
              [ProductTypeName] NVARCHAR(50) ,
              [ProductName] NVARCHAR(50) ,
              [ProductDescription] NVARCHAR(200) ,
              [side] VARCHAR(5) ,
              [sidecount] VARCHAR(1) ,
              [MOBOMQty] FLOAT(8) ,
              [SMTMountQty] FLOAT(8) ,
              [NeedRequestqty] DECIMAL(18, 4) ,
              [IssuedQty] FLOAT(8) ,
              [ItemIssuedQty] FLOAT(8) ,
              [LGORT] NVARCHAR(50) ,
              [WHPerson] NVARCHAR(50) ,
              [站位/数量] NVARCHAR(500)
            );


        INSERT  INTO @TempMO ( MOId, ProductId, MOERPStatus, CreateDate )
                SELECT DISTINCT
                        MO.MOId, MO.ProductId, MO.MOERPStatus, MIN(StockList_MO.CreateDate)
                FROM    MO (NOLOCK)
                INNER JOIN StockList_MO (NOLOCK) ON MO.MOId = StockList_MO.MOId
                WHERE   StockList_MO.StockListId = @I_ParentPKId
                GROUP BY MO.MOId, ProductId, MO.MOERPStatus;



				-- ( '已结算', '已过帐的货物移动', '预花费' )
        INSERT  INTO @MOItem ( MOItemId, MOId, LineSequence, ProductId, WareHouseId, ItemRequiredQty, ItemIssuedQty,
                               WHPerson, CreateDate, Lgort )
                SELECT  DISTINCT
                        MOItem.MOItemId, MOItem.MOId, MOItem.LineSequence, MOItem.ProductId, '',--Workcenter.WorkcenterId,
                        MOItem.ItemQtyRequired,
                        CASE WHEN ISNULL(Product.ProductTypeSTDID, '') = @ProductTypeAId
                             THEN ISNULL(MOItem.ItemQtyIssuedA, 0)
                             ELSE ISNULL(MOItem.ItemQtyIssued, 0)
                        END ItemQtyIssued, Product.WHPerson, MO.CreateDate, MOItem.LGORT
                FROM    @TempMO MO
                INNER JOIN MOItem(NOLOCK) ON MOItem.MOId = MO.MOId
                INNER JOIN Product(NOLOCK) ON MOItem.ProductId = Product.ProductId
                LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId --AND Product_LGORT.LGORT = MOItem.LGORT
                --LEFT JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Product_LGORT.LGORT
                WHERE   MOItem.DeleteFlag <> 'X' AND MOItem.LineSequence <> '0000'; --OR FeedBackQty >0  
				
	
	
		--'A,B,AB 类'
		--PRINT 'A,B,AB 烧录类'
		IF EXISTS(SELECT 1 FROM dbo.StockListSMTMount WHERE StockListId=@I_ParentPKId)       ---raoym 20240729 ----
		BEGIN
			DELETE FROM dbo.StockListSMTMount WHERE StockListId = @I_ParentPKId 
		END
        


        INSERT  INTO @MOItemSMT ( MOItemId, LineSequence, WareHouseId, MOId, ProductId, ItemRequiredQty, ItemIssuedQty,
                                  IsCompete, WHPerson, CreateDate, SMTMountItemId, SLotNO, SLotNORequesdQty, Side )
                EXEC TxnBase_CheckStockListSMTMountViewLoss
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                    @I_LanguageId = '' ,                         -- char(1)
                    @I_PlugInCommand = '' ,                      -- varchar(5)
                    @I_OrBitUserId = '' ,                        -- char(12)
                    @I_OrBitUserName = N'' ,                     -- nvarchar(100)
                    @I_ResourceId = '' ,                         -- char(12)
                    @I_ResourceName = N'' ,                      -- nvarchar(100)
                    @FactoryId = @FactoryId ,                            -- char(12)
                    @StockListId = @I_ParentPKId ,                       -- char(12)
                    @WorkCenterId = N'' ,                         -- char(12)
                    @ProductTypeSTDId = 'PSTD00000001,PSTD00000002,PSTD00000008,PSTD00000006';                       -- char(12

		--	SELECT *  FROM @MOItemSMT  
         
		--SELECT * FROM product WHERE prdname ='314FT24C084'
        DECLARE @CheckMoside TABLE
            (
              moid VARCHAR(12) ,
              cnt INT ,
              side VARCHAR(5) ,
              StockListId VARCHAR(12)
            );
        INSERT  INTO @CheckMoside ( moid, cnt, StockListId )
                SELECT  MOId, COUNT(1), StockListId
                FROM    dbo.StockList_MO
                WHERE   StockListId = @I_ParentPKId
                GROUP BY MOId, StockListId;

        UPDATE  b
        SET     b.cnt = 2
        FROM    dbo.StockList_MO A
        INNER JOIN @CheckMoside b ON b.moid = A.MOId
        WHERE   A.StockListId = @I_ParentPKId AND BoardFace = 'AB';
		 --DELETE @CheckMoside WHERE cnt = 1
        UPDATE  b
        SET     b.side = A.BoardFace
        FROM    dbo.StockList_MO A
        INNER JOIN @CheckMoside b ON b.moid = A.MOId
        WHERE   A.StockListId = @I_ParentPKId AND b.cnt = 1;

        INSERT  INTO @MOItemTable ( MOName, MOItemId, LineSequence, ProductTypeName, ProductName, ProductDescription,
                                    ItemRequiredQty, ItemIssuedQty, 剩余数量, LGORT, WHPerson, CreateDate, SLotNO,
                                    SLotNORequesdQty, Productid, side )
                SELECT DISTINCT
                        MO.MOName, MI.MOItemId, MI.LineSequence, ProductTypeName, prdname, ProductDescription,
                        CAST(ISNULL(MI.ItemRequiredQty, 0) AS INT), CAST(ISNULL(MI.ItemIssuedQty, 0) AS INT),
                        CAST(ISNULL(MI.ItemRequiredQty, 0) - ISNULL(MI.ItemIssuedQty, 0) AS INT) AS '剩余数量', --RequiredQty ,
                        MI.Lgort,--'','','',0
                        ISNULL(MI.WHPerson, ''), ISNULL(MI.CreateDate, ''), ISNULL(SML.SLotNO, ''),
                        CAST(ISNULL(SML.SLotNORequesdQty, 0) AS INT) AS SLotNORequesdQty, MI.ProductId, SML.Side
                FROM    @MOItem MI
                LEFT JOIN @MOItemSMT SML ON ISNULL(SML.MOItemId, '') = MI.MOItemId
                LEFT JOIN MO (NOLOCK) ON MO.MOId = MI.MOId
                LEFT JOIN Product (NOLOCK) ON MI.ProductId = Product.ProductId
              --  INNER JOIN ProductRoot (NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId --AND mi.Lgort = dbo.Product_LGORT.LGORT
                LEFT JOIN ProductTypeSTD (NOLOCK) ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
                WHERE   ProductTypeName IN ( 'A类', 'B类', 'AB类', '烧录类' );-- AND mi.ProductId ='PRD10000DMPM'
			
		--IF @I_ParentPKId ='STLI000002U5'
		--BEGIN
		--     SELECT SUM(ItemRequiredQty) FROM @MOItem WHERE ProductId ='PRD100002K7U'
  --           SELECT SUM(NeedRequestqty) FROM @MOItemTable WHERE ProductId ='PRD100002K7U'
		--END
			-------------------删除AB面重复的物料需求数量  raoym  20240809------------------------------------
		--DELETE a FROM @MOItemTable a INNER JOIN dbo.StockListSMTMount b ON b.MOItemId = a.MOItemId
		--INNER JOIN moitem c (NOLOCK) ON c.moitemid = b.moitemid AND b.ItemRequiredQty = c.ItemQtyRequired
		--WHERE b.StockListId <> @I_ParentPKId AND b.ItemRequiredQty=a.ItemRequiredQty

		--DELETE  a FROM @MOItemTable A INNER JOIN moitem B (NOLOCK) ON b.MOItemId=a.MOItemId
		--LEFT JOIN dbo.StockListSMTMount c ON c.MOItemId = B.MOItemId
		--WHERE a.ItemRequiredQty = B.ItemQtyRequired AND b.ItemQtyRequired=b.ItemQtyIssued
		--AND c.StockListId <> @I_ParentPKId
	
		-------------------删除AB面重复的物料需求数量  raoym 20240809------------------------------------

        UPDATE  a
        SET     a.side = IIF(ISNULL(a.side, '') = '', e.side, a.side)
        FROM    @MOItemTable a
        INNER JOIN MO b ON b.MOName = a.MOName
        LEFT JOIN @CheckMoside e ON e.moid = b.MOId AND e.cnt = 1
        WHERE   ISNULL(a.side, '') = '';
		
		 
	 
        --UPDATE  a
        --SET     a.SideCount = IIF(ISNULL(e.cnt, 0) >= 2, 'S', c.SideCount),
        --        a.side = IIF(ISNULL(e.side, '') = '', a.side, e.side)
        --FROM    @MOItemTable a
        --INNER JOIN MO b ON b.MOName = a.MOName
        --LEFT JOIN @CheckMoside e ON e.moid = b.MOId AND e.cnt >= 2
        --INNER JOIN Product c ON c.ProductId = b.ProductId;	
      
	   --------------------------------raoym  20240513 --------------------------------
	  -- SELECT * FROM stocklist WHERE stocklistname='STL240518N0001'
		IF @I_ParentPKId IN('STLI000005ML','STLI000005NH','STLI000005NW','STLI000005ON','STLI000005P0')
		BEGIN
			UPDATE  a
			SET     a.SideCount = IIF(ISNULL(e.cnt, 0) >= 2, 'D', c.SideCount),
					a.side = IIF(ISNULL(e.side, '') = '', a.side, e.side)
			FROM    @MOItemTable a
			INNER JOIN MO b ON b.MOName = a.MOName
			LEFT JOIN @CheckMoside e ON e.moid = b.MOId AND e.cnt >= 2
			INNER JOIN Product c ON c.ProductId = b.ProductId;
		END
		ELSE
		BEGIN
		 	
		
			UPDATE  a
			SET     a.SideCount = IIF(ISNULL(e.cnt, 0) >= 2, 'S', c.SideCount),
					a.side = IIF(ISNULL(e.side, '') = '', a.side, e.side)
			FROM    @MOItemTable a
			INNER JOIN MO b ON b.MOName = a.MOName
			LEFT JOIN @CheckMoside e ON e.moid = b.MOId AND e.cnt >= 2
			INNER JOIN Product c ON c.ProductId = b.ProductId;
		END
        --------------------------------raoym  20240513 --------------------------------



        INSERT  INTO @EXPORT ( MOName, MOItemId, LineSequence, ProductTypeName, ProductName, ProductDescription, side,
                               sidecount, MOBOMQty, SMTMountQty, NeedRequestqty, IssuedQty, ItemIssuedQty, LGORT,
                               WHPerson, [站位/数量] )
                SELECT  DISTINCT
                        a.MOName, a.MOItemId, a.LineSequence, a.ProductTypeName, a.ProductName, a.ProductDescription,
                        a.side, a.SideCount, ISNULL(a.ItemRequiredQty, 0) AS MOBOMQty,
                        ISNULL(SUM(a.SLotNORequesdQty), 0) AS SMTMountQty, NeedRequestqty,
                        ISNULL(CONVERT(FLOAT, (
                                                SELECT  SUM(ISNULL(ProductIssueMOItem.ItemIssuedQty, 0))
                                                FROM    ProductIssueMOItem
                                                WHERE   ProductIssueMOItem.MOItemId = a.MOItemId AND ProductIssueMOItem.StockListID = @I_ParentPKId
                                              )), 0) AS IssuedQty, ISNULL(a.ItemIssuedQty, 0) AS ItemIssuedQty, a.LGORT,
                        a.WHPerson,
                        [站位/数量] = STUFF((
                                          SELECT    '；' + CONVERT (VARCHAR, SLotNO + '/' + CAST(SLotNORequesdQty AS NVARCHAR(50)))
                                          FROM      @MOItemTable b
                                          WHERE     a.MOName = b.MOName AND a.MOItemId = b.MOItemId AND a.LineSequence = b.LineSequence AND a.ProductTypeName = b.ProductTypeName AND a.ProductName = b.ProductName AND a.ProductDescription = b.ProductDescription AND a.ItemRequiredQty = b.ItemRequiredQty AND a.ItemIssuedQty = b.ItemIssuedQty AND a.剩余数量 = b.剩余数量 AND a.LGORT = b.LGORT AND a.WHPerson = b.WHPerson
                                        FOR
                                          XML PATH('')
                                        ), 1, 1, '')
                FROM    @MOItemTable a
                GROUP BY a.MOName, a.MOItemId, a.LineSequence, a.ProductTypeName, a.ProductName, a.ProductDescription,
                        a.side, a.SideCount, a.ItemRequiredQty, a.ItemIssuedQty, a.剩余数量, a.LGORT, a.WHPerson,
                        a.NeedRequestqty;
      
	  --SELECT * FROM @EXPORT WHERE ProductName ='30210606051'
	  --RETURN 
      
	   
        UPDATE  a
        SET     a.Moid = b.MOId,
                a.NeedRequestqty = CASE WHEN sidecount = 'S' THEN a.MOBOMQty
                                        WHEN side = 'B' AND ( a.MOBOMQty - a.SMTMountQty ) / a.MOBOMQty > 0.1 AND ISNULL(a.MOBOMQty,
                                                                                                        0) > 0
                                        THEN a.SMTMountQty
                                        WHEN side = 'B' AND ( a.MOBOMQty - a.SMTMountQty ) / a.MOBOMQty < 0.1 AND ISNULL(a.MOBOMQty,
                                                                                                        0) > 0 AND SMTMountQty > 0
                                        THEN a.MOBOMQty
                                        WHEN side = 'A' AND ( a.MOBOMQty - a.SMTMountQty ) / a.MOBOMQty > 0.1 AND ISNULL(a.MOBOMQty,
                                                                                                        0) > 0 AND SMTMountQty > 0
                                        THEN a.SMTMountQty + ( CAST(a.MOBOMQty AS INT) % CAST(b.MOQtyRequired AS INT) )
                                        WHEN side = 'A' AND ( a.MOBOMQty - a.SMTMountQty ) / b.MOQtyRequired < 0.1 AND ISNULL(a.MOBOMQty,
                                                                                                        0) > 0 AND SMTMountQty > 0
                                        THEN a.MOBOMQty
                                        WHEN side = 'AB' THEN a.MOBOMQty
                                   END
        FROM    @EXPORT a
        INNER JOIN MO b ON b.MOName = a.MOName AND a.MOBOMQty > 0;  

		



        DECLARE @SingleMo TABLE ( Moid VARCHAR(12) );
        INSERT  INTO @SingleMo ( Moid )
                SELECT DISTINCT
                        a.moid
                FROM    @CheckMoside a
                INNER JOIN dbo.StockList_MO b ON b.MOId = a.moid AND b.BoardFace = 'B' AND b.StockListId <> a.StockListId
                WHERE   a.side = 'A';

		--SELECT * from @CheckMoside  WHERE moid ='MOD10000BUXG'
        UPDATE  a
        SET     a.NeedRequestqty = 0
        FROM    @EXPORT a
        INNER JOIN @SingleMo b ON b.Moid = a.Moid
        WHERE   LEFT(a.ProductName, 3) = '303' OR LEFT(a.ProductName, 4) IN ( 'K303', 'Z303', 'N303', 'S303' ) OR LEFT(a.ProductName,
                                                                                                        1) = '6' OR LEFT(a.ProductName,
                                                                                                        2) IN ( 'K6',
                                                                                                        'N6', 'Z6', 'S6' );

        UPDATE  a
        SET     a.NeedRequestqty = a.MOBOMQty
        FROM    @EXPORT a
        LEFT JOIN @SingleMo b ON b.Moid = a.Moid
        WHERE   (
                  LEFT(a.ProductName, 3) = '303' OR LEFT(a.ProductName, 4) IN ( 'K303', 'Z303', 'N303', 'S303' ) OR LEFT(a.ProductName,
                                                                                                        1) = '6' OR LEFT(a.ProductName,
                                                                                                        2) IN ( 'K6',
                                                                                                        'N6', 'Z6', 'S6' )
                ) AND b.Moid IS NULL;

		 
	
		PRINT 1

        SELECT  MOName, LineSequence, ProductTypeName, ProductName, a.ProductDescription, side, a.sidecount, MOBOMQty,
                SMTMountQty, NeedRequestqty, IssuedQty, ItemIssuedQty, LGORT, a.WHPerson, [站位/数量],ISNULL(b.IsBigTray,0) AS '是否大料盘'
        FROM    @EXPORT a 
		INNER JOIN product b ON b.prdname=a.ProductName -- WHERE MOBOMQty + ISNULL(SMTMountQty,0) > 0	


	--MOName,  MOItemId, LineSequence, ProductTypeName, ProductName, ProductDescription, side,
 --              sidecount, MOBOMQty, SMTMountQty, NeedRequestqty, IssuedQty, ItemIssuedQty, LGORT, WHPerson, [站位/数量]

        RETURN 0;

    END TRY
    BEGIN CATCH

        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
    RETURN 0;
END;




















