
-- =============================================
-- Author:		<andraw>
-- Create date: <07  6 2016  6:25PM>
-- Description:	为_Ls创建导航树视图
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceAQtyTreeView]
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
        DECLARE @ProductTypeSTD VARCHAR(500)= '';
        DECLARE @ProductTypeAId CHAR(12)= '';
        DECLARE @ProductTypeBId CHAR(12)= '';
        DECLARE @ProductTypeABId CHAR(12)= '';
        DECLARE @Productallotid CHAR(12)= '';

        SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId
        FROM    SysUser(NOLOCK)
        WHERE   UserId = @I_OrBitUserId;

        SELECT  @ToWorkcenterId = ToWorkcenterId, @FactoryId = FactoryId, @Productallotid = ProductAllotId
        FROM    MaterialIssuance(NOLOCK)
        WHERE   MaterialIssuanceID = @I_ParentPKId;

        SELECT  @WorkcenterName = WorkcenterName
        FROM    Workcenter
        WHERE   WorkcenterId = @ToWorkcenterId;
		--@ProductTypeSTD

        SELECT  @ProductTypeSTD = @ProductTypeSTD + IIF(ISNULL(@ProductTypeSTD, '') <> '', ';' + RTRIM(ProductTypeSTDID), RTRIM(ProductTypeSTDID))
        FROM    ProductTypeSTD
        WHERE   ProductTypeName IN ( 'A类', 'B类', 'AB类' );
		--SELECT @ProductTypeSTD

        SELECT  @ProductTypeBId = ProductTypeSTDID
        FROM    ProductTypeSTD
        WHERE   ProductTypeName = 'B类';

        SELECT  @ProductTypeABId = ProductTypeSTDID
        FROM    ProductTypeSTD
        WHERE   ProductTypeName = 'AB类';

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
              ABSIDE VARCHAR(10)
            );


			DECLARE @MOList TABLE
			(
				MaterialIssuanceId CHAR(12),
				MOId CHAR(12),
				ProductId CHAR(12),
				CreateDate DATETIME, 
				Sidecount NVARCHAR(20)
			)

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
              Allotqty DECIMAL(18, 4) ,
              Productid VARCHAR(12)
			  ,sidecount NVARCHAR(20)
			  ,moid CHAR(12)
            );

        INSERT  INTO @TempMO ( MOId, ProductId, MOERPStatus, CreateDate )
                SELECT DISTINCT
                        MO.MOId, MO.ProductId, MO.MOERPStatus, MIN(MaterialIssuanceMO.CreateDate)
                FROM    MO (NOLOCK)
                INNER JOIN MaterialIssuanceMO (NOLOCK) ON MO.MOId = MaterialIssuanceMO.MOId
                WHERE   MO.FactoryId = @FactoryId AND MaterialIssuanceId = @I_ParentPKId
                GROUP BY MO.MOId, ProductId, MO.MOERPStatus;

        SELECT  MOItemId, SUM(ISNULL(ItemIssuedQty, 0)) AS ItemIssuedQty
        INTO    #tmpmoitem
        FROM    dbo.ProductIssueMOItem
        WHERE   MaterialIssuanceId = @I_ParentPKId
        GROUP BY MOItemId;

		INSERT INTO @MOList
		(
		    MaterialIssuanceId,
		    MOId,
		    ProductId,
		    CreateDate,
		    Sidecount
		)
		SELECT   a.MaterialIssuanceID, a.MOId, b.ProductId, MIN(a.CreateDate), COUNT(1)
		FROM MaterialIssuanceMO a 
		INNER JOIN mo b ON b.MOId = a.MOId 
		WHERE a.MaterialIssuanceId = @I_ParentPKId
		   GROUP BY a.MaterialIssuanceID, a.MOId, ProductId;

        UPDATE  b
        SET     b.ItemQtyIssued = a.ItemIssuedQty
        FROM    #tmpmoitem a
        INNER JOIN MOItem b ON b.MOItemId = a.MOItemId;

				-- ( '已结算', '已过帐的货物移动', '预花费' )
        INSERT  INTO @MOItem ( MOItemId, MOId, LineSequence, ProductId, WareHouseId, ItemRequiredQty, ItemIssuedQty,
                               WHPerson, CreateDate, Lgort )
                SELECT  MOItem.MOItemId, MOItem.MOId, MOItem.LineSequence, MOItem.ProductId, Workcenter.WorkcenterId,
                        MOItem.ItemQtyRequired,
                        CASE WHEN ISNULL(Product.ProductTypeSTDID, '') = @ProductTypeAId
                             THEN ISNULL(MOItem.ItemQtyIssuedA, 0)
                             ELSE ISNULL(MOItem.ItemQtyIssued, 0)
                        END ItemQtyIssued, Product.WHPerson, MO.CreateDate, MOItem.LGORT
                FROM    MOItem(NOLOCK)
                INNER JOIN @TempMO MO ON MOItem.MOId = MO.MOId AND MOItem.ProductId <> MO.ProductId
                INNER JOIN Product(NOLOCK) ON MOItem.ProductId = Product.ProductId
                INNER JOIN ProductRoot(NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
                LEFT JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Product_LGORT.LGORT
                WHERE   (
                          MOItem.DeleteFlag <> 'X' OR MOItem.ItemQtyIssued > 0
                        ) OR FeedBackQty > 0;  --  ISNULL(DENMNG,0) > 0;

      --IF @I_ParentPKId ='MTLC00001JEA'
	     --SELECT  MOItem.MOItemId, MOItem.MOId, MOItem.LineSequence, MOItem.ProductId, Workcenter.WorkcenterId,
      --                  MOItem.ItemQtyRequired,
      --                  CASE WHEN ISNULL(Product.ProductTypeSTDID, '') = @ProductTypeAId
      --                       THEN ISNULL(MOItem.ItemQtyIssuedA, 0)
      --                       ELSE ISNULL(MOItem.ItemQtyIssued, 0)
      --                  END ItemQtyIssued, Product.WHPerson, MO.CreateDate, MOItem.LGORT
      --          FROM    MOItem(NOLOCK)
      --          INNER JOIN @TempMO MO ON MOItem.MOId = MO.MOId AND MOItem.ProductId <> MO.ProductId
      --          INNER JOIN Product(NOLOCK) ON MOItem.ProductId = Product.ProductId
      --          INNER JOIN ProductRoot(NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
      --          LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
      --          LEFT JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Product_LGORT.LGORT
      --          WHERE     MOItem.DeleteFlag <> 'X' OR FeedBackQty >0  --  ISNULL(DENMNG,0) > 0;



				--ISNULL(MO.MOERPStatus, '') <> '已释放' AND (
    --                                                              ItemQtyRequired > 0 OR ItemQtyIssued > 0
    --                                                            );

		
        --INSERT  INTO @MOItem ( MOItemId, MOId, LineSequence, ProductId, WareHouseId, ItemRequiredQty, ItemIssuedQty,
        --                       WHPerson, CreateDate, Lgort )
        --        SELECT  MOItem.MOItemId, MOItem.MOId, MOItem.LineSequence, MOItem.ProductId, Workcenter.WorkcenterId,
        --                MOItem.ItemQtyRequired,
        --                CASE WHEN ISNULL(Product.ProductTypeSTDID, '') = @ProductTypeAId
        --                     THEN ISNULL(MOItem.ItemQtyIssuedA, 0)
        --                     ELSE ISNULL(MOItem.ItemQtyIssued, 0)
        --                END ItemQtyIssued, Product.WHPerson, MO.CreateDate, MOItem.LGORT
        --        FROM    MOItem(NOLOCK)
        --        INNER JOIN @TempMO MO ON MOItem.MOId = MO.MOId AND MOItem.ProductId <> MO.ProductId
        --        INNER JOIN Product(NOLOCK) ON MOItem.ProductId = Product.ProductId
        --        INNER JOIN ProductRoot(NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
        --        LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
        --        LEFT JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Product_LGORT.LGORT
        --        WHERE   ISNULL(MO.MOERPStatus, '') = '已释放' AND MOItem.DeleteFlag <> 'X'; --and  ItemQtyRequired  > 0

        IF @I_ParentPKId <> '' AND EXISTS ( SELECT  1
                                            FROM    MaterialIssuance
                                            WHERE   MaterialIssuanceID = @I_ParentPKId AND ISNULL(Sequence, '') = '' AND ATypeSequence IS NOT NULL ) --当SaveData执行完成后刷新单行时执行
        BEGIN

			PRINT @WorkcenterName
			PRINT @FactoryId

            IF @WorkcenterName LIKE 'S%'   --SMT
            BEGIN
                SET @ProductTypeAId = '';
			--A类
                INSERT  INTO @MOItemSMT ( MOItemId, LineSequence, WareHouseId, MOId, ProductId, ItemRequiredQty,
                                          ItemIssuedQty, IsCompete, WHPerson, CreateDate, SMTMountItemId, SLotNO,
                                          SLotNORequesdQty, ABSIDE )
                        EXEC TxnBase_CheckProductIssueSMTMountViewmhy
                            @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                            @I_LanguageId = '' ,                         -- char(1)
                            @I_PlugInCommand = '' ,                      -- varchar(5)
                            @I_OrBitUserId = '' ,                        -- char(12)
                            @I_OrBitUserName = N'' ,                     -- nvarchar(100)
                            @I_ResourceId = '' ,                         -- char(12)
                            @I_ResourceName = N'' ,                      -- nvarchar(100)
                            @FactoryId = @FactoryId ,                            -- char(12)
                            @ProductIssutId = @I_ParentPKId ,                       -- char(12)
                            @WorkCenterId = @ToWorkcenterId ,                         -- char(12)
                            @ProductTypeSTDId = @ProductTypeSTD;                       -- char(12)

                PRINT @I_ParentPKId + '/' + @FactoryId + '/' + @ToWorkcenterId + '/' + @ProductTypeSTD;
			--B类
   --             INSERT  INTO @MOItemSMT (  MOItemId, LineSequence, WareHouseId, MOId, ProductId, ItemRequiredQty,
   --                                       ItemIssuedQty, IsCompete, WHPerson, CreateDate, SMTMountItemId, SLotNO,
   --                                       SLotNORequesdQty )
   --                     EXEC TxnBase_CheckProductIssueSMTMountView
   --                         @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
   --                         @I_LanguageId = '' ,                         -- char(1)
   --                         @I_PlugInCommand = '' ,                      -- varchar(5)
   --                         @I_OrBitUserId = '' ,                        -- char(12)
   --                         @I_OrBitUserName = N'' ,                     -- nvarchar(100)
   --                         @I_ResourceId = '' ,                         -- char(12)
   --                         @I_ResourceName = N'' ,                      -- nvarchar(100)
   --                         @FactoryId = @FactoryId ,                            -- char(12)
   --                         @ProductIssutId = @I_ParentPKId ,                       -- char(12)
   --                         @WorkCenterId = @ToWorkcenterId ,                         -- char(12)
   --                         @ProductTypeSTDId = @ProductTypeBId;                       -- char(12)

			----AB类
   --             INSERT  INTO @MOItemSMT (  MOItemId, LineSequence, WareHouseId, MOId, ProductId, ItemRequiredQty,
   --                                       ItemIssuedQty, IsCompete, WHPerson, CreateDate, SMTMountItemId, SLotNO,
   --                                       SLotNORequesdQty )
   --                     EXEC TxnBase_CheckProductIssueSMTMountView
   --                         @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
   --                         @I_LanguageId = '' ,                         -- char(1)
   --                         @I_PlugInCommand = '' ,                      -- varchar(5)
   --                         @I_OrBitUserId = '' ,                        -- char(12)
   --                         @I_OrBitUserName = N'' ,                     -- nvarchar(100)
   --                         @I_ResourceId = '' ,                         -- char(12)
   --                         @I_ResourceName = N'' ,                      -- nvarchar(100)
   --                         @FactoryId = @FactoryId ,                            -- char(12)
   --                         @ProductIssutId = @I_ParentPKId ,                       -- char(12)
   --                         @WorkCenterId = @ToWorkcenterId ,                         -- char(12)
   --                         @ProductTypeSTDId = @ProductTypeABId;                       -- char(12)
	
                INSERT  INTO @MOItemTable ( moid,MOName, MOItemId, LineSequence, ProductTypeName, ProductName,
                                            ProductDescription, ItemRequiredQty, ItemIssuedQty, 剩余数量, LGORT, WHPerson,
                                            CreateDate, SLotNO, SLotNORequesdQty, Productid )
                        SELECT MI.MOId, MO.MOName, MI.MOItemId, MI.LineSequence, ProductTypeName, ProductName,
                                ProductDescription, CAST(ISNULL(MI.ItemRequiredQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemIssuedQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemRequiredQty, 0) - ISNULL(MI.ItemIssuedQty, 0) AS INT) AS '剩余数量', --RequiredQty ,
                                MI.Lgort,--'','','',0
                                ISNULL(MI.WHPerson, ''), ISNULL(MI.CreateDate, ''), ISNULL(SML.SLotNO, ''),
                                CAST(ISNULL(SML.SLotNORequesdQty, 0) AS INT) AS SLotNORequesdQty, MI.ProductId
                        FROM    @MOItem MI
                        LEFT JOIN @MOItemSMT SML ON ISNULL(SML.MOItemId, '') = MI.MOItemId
                        INNER JOIN MO (NOLOCK) ON MO.MOId = MI.MOId
                        INNER JOIN Product (NOLOCK) ON MI.ProductId = Product.ProductId
                        INNER JOIN ProductRoot (NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                        LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
                        INNER JOIN ProductTypeSTD (NOLOCK) ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
                        WHERE   ProductTypeName IN ( 'A类', 'B类', 'AB类' )
                        ORDER BY ProductName;



					-- UPDATE  a
					--SET     a.SideCount = IIF(ISNULL(e.Sidecount, 0) >= 2, 'S', 'D')
					--FROM    @MOItemTable a
					--INNER JOIN @MOList e ON e.MOId = a.MOID
					--WHERE   a.SideCount IS NULL AND ISNULL(a.ItemRequiredQty, 0) > 0; 

					UPDATE a
					SET a.sidecount=b.SideCount
					FROM @MOItemTable a 
					INNER JOIN mo m ON m.MOId = a.moid
					INNER JOIN dbo.Product b ON b.ProductId = m.Productid

            END;


			--IF @I_OrBitUserName='2061399'
			--BEGIN
            


			--	SELECT * FROM @MOList

			--	SELECT * FROM @MOItemTable
			--END


            IF @WorkcenterName LIKE '[AD]%'--DIP\AOI
            BEGIN
                INSERT  INTO @MOItemTable ( MOName, MOItemId, LineSequence, ProductTypeName, ProductName,
                                            ProductDescription, ItemRequiredQty, ItemIssuedQty, 剩余数量, LGORT, WHPerson,
                                            CreateDate, Productid )
                        SELECT  MO.MOName, MI.MOItemId, MI.LineSequence, ProductTypeName, ProductName,
                                ProductDescription, CAST(ISNULL(MI.ItemRequiredQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemIssuedQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemRequiredQty, 0) - ISNULL(MI.ItemIssuedQty, 0) AS INT) AS '剩余数量', --RequiredQty ,
                                MI.Lgort,--'','','',0
                                ISNULL(MI.WHPerson, ''), ISNULL(MI.CreateDate, ''), MI.ProductId
                        FROM    @MOItem MI
                        LEFT JOIN MOItem ON MOItem.MOItemId = MI.MOItemId
                        INNER JOIN MO (NOLOCK) ON MO.MOId = MI.MOId
                        INNER JOIN Product (NOLOCK) ON MI.ProductId = Product.ProductId
                        INNER JOIN ProductRoot (NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                        LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
                        INNER JOIN ProductTypeSTD (NOLOCK) ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
                        WHERE   ProductTypeName IN ( 'A类', 'B类', 'AB类' ) AND LEFT(prdname, 2) <> '60'
                        ORDER BY ProductName;
            END;
                
            IF @WorkcenterName LIKE 'C%'   --CKD
            BEGIN
                INSERT  INTO @MOItemTable ( MOName, MOItemId, LineSequence, ProductTypeName, ProductName,
                                            ProductDescription, ItemRequiredQty, ItemIssuedQty, 剩余数量, LGORT, WHPerson,
                                            CreateDate, Productid )
                        SELECT  MO.MOName, MI.MOItemId, MI.LineSequence, ProductTypeName, ProductName,
                                ProductDescription, CAST(ISNULL(MI.ItemRequiredQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemIssuedQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemRequiredQty, 0) - ISNULL(MI.ItemIssuedQty, 0) AS INT) AS '剩余数量', --RequiredQty ,
                                MI.Lgort,--'','','',0
                                ISNULL(MI.WHPerson, ''), ISNULL(MI.CreateDate, ''), MI.ProductId
                        FROM    @MOItem MI
                        LEFT JOIN MOItem ON MOItem.MOItemId = MI.MOItemId
                        INNER JOIN MO (NOLOCK) ON MO.MOId = MI.MOId
                        INNER JOIN Product (NOLOCK) ON MI.ProductId = Product.ProductId
                        INNER JOIN ProductRoot (NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                        LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
                        INNER JOIN ProductTypeSTD (NOLOCK) ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
                        WHERE   ProductTypeName IN ( 'A类', 'B类', 'C类', '烧录类' ) AND LEFT(prdname, 2) <> '60'
                        ORDER BY ProductName;
            END;
               
            IF @WorkcenterName LIKE 'V%'   --VS1
            BEGIN
                INSERT  INTO @MOItemTable ( MOName, MOItemId, LineSequence, ProductTypeName, ProductName,
                                            ProductDescription, ItemRequiredQty, ItemIssuedQty, 剩余数量, LGORT, WHPerson,
                                            CreateDate, Productid )
                        SELECT  MO.MOName, MI.MOItemId, MI.LineSequence, ProductTypeName, ProductName,
                                ProductDescription, CAST(ISNULL(MI.ItemRequiredQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemIssuedQty, 0) AS INT),
                                CAST(ISNULL(MI.ItemRequiredQty, 0) - ISNULL(MI.ItemIssuedQty, 0) AS INT) AS '剩余数量', --RequiredQty ,
                                MI.Lgort,--'','','',0
                                ISNULL(MI.WHPerson, ''), ISNULL(MI.CreateDate, ''), MI.ProductId
                        FROM    @MOItem MI
                        LEFT JOIN MOItem ON MOItem.MOItemId = MI.MOItemId
                        INNER JOIN MO (NOLOCK) ON MO.MOId = MI.MOId
                        INNER JOIN Product (NOLOCK) ON MI.ProductId = Product.ProductId
                        INNER JOIN ProductRoot (NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                        LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
                        INNER JOIN ProductTypeSTD (NOLOCK) ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
                        WHERE   ProductTypeName IN ( 'A类', 'B类', 'C类', 'AB类', '烧录类' ) --AND LEFT(prdname, 2) <> '60'
                        ORDER BY ProductName;
            END;

		

            SELECT  a.MOName, a.MOItemId, a.LineSequence, a.ProductTypeName, a.ProductName, a.ProductDescription,
                    ISNULL(a.ItemRequiredQty, 0) AS MOBOMQty, 
					CASE
					WHEN a.sidecount ='S' THEN   ISNULL(a.ItemRequiredQty, 0) 
					ELSE 
					ISNULL(SUM(a.SLotNORequesdQty), 0) 
					END  AS SMTMountQty,
                    ISNULL(b.ItemQty, 0) AS '转寄存数量',
                    ISNULL(CONVERT(FLOAT, (
                                            SELECT  SUM(ISNULL(ProductIssueMOItem.ItemIssuedQty, 0))
                                            FROM    ProductIssueMOItem
                                            WHERE   ProductIssueMOItem.MOItemId = a.MOItemId AND ProductIssueMOItem.MaterialIssuanceId = @I_ParentPKId
                                          )), 0) AS IssuedQty, ISNULL(a.ItemIssuedQty, 0) AS ItemIssuedQty, 剩余数量,
                    a.LGORT, a.WHPerson,
                    [站位/数量] = STUFF((
                                      SELECT    '；' + CONVERT (VARCHAR, SLotNO + '/' + CAST(SLotNORequesdQty AS NVARCHAR(50)))
                                      FROM      @MOItemTable b
                                      WHERE     a.MOName = b.MOName AND a.MOItemId = b.MOItemId AND a.LineSequence = b.LineSequence AND a.ProductTypeName = b.ProductTypeName AND a.ProductName = b.ProductName AND a.ProductDescription = b.ProductDescription AND a.ItemRequiredQty = b.ItemRequiredQty AND a.ItemIssuedQty = b.ItemIssuedQty AND a.剩余数量 = b.剩余数量 AND a.LGORT = b.LGORT AND a.WHPerson = b.WHPerson
                                    FOR
                                      XML PATH('')
                                    ), 1, 1, ''),k.VendorName
            FROM    @MOItemTable a
            LEFT JOIN ProductAllotItem b ON b.ProductId = a.Productid AND ProductAllotId = @Productallotid
			LEFT JOIN (	SELECT a.MOItemId,MIN(f.VendorName) VendorName FROM @MOItemTable  a 
						LEFT JOIN dbo.ProductIssueMOItem b ON b.MOItemId = a.MOItemId
						LEFT JOIN dbo.MaterialIssuanceItem c (NOLOCK) ON c.MaterialIssuanceID=b.MaterialIssuanceId AND c.ProductId=b.ProductId
						LEFT JOIN dbo.MaterialIssuanceItemLot d (NOLOCK) ON d.MaterialIssuanceItemID=c.MaterialIssuanceItemID
						LEFT JOIN dbo.WW_RMInventory e (NOLOCK) ON e.LotSN=d.LotSN AND e.lotsn NOT LIKE 'R寄存仓%'
						LEFT JOIN dbo.Vendor f (NOLOCK) ON e.VendorId=f.VendorId
						GROUP BY a.MOItemId) k ON k.MOItemId = a.MOItemId
            GROUP BY b.ItemQty, a.MOName, a.MOItemId, a.LineSequence, a.ProductTypeName, a.ProductName,
                    a.ProductDescription, a.ItemRequiredQty, a.ItemIssuedQty, a.剩余数量, a.LGORT, a.WHPerson,a.sidecount,k.VendorName

            RETURN 0;

        END;
    END TRY
    BEGIN CATCH

        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
    RETURN 0;
END;

