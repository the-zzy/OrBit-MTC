

/*

EXEC dbo.MaterialIssuanceQtyTreeView
    @I_ReturnMessage = N'' , -- nvarchar(max)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_FiltCondition = N'' , -- nvarchar(max)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKId = '' , -- char(12)
    @I_ParentPKId = 'MTLC000016WK' , -- char(12)
    @I_Parameter = N'' -- nvarchar(100)



*/

-- =============================================
-- Author:		<andraw>
-- Create date: <07  6 2016  6:25PM>
-- Description:	为_Ls创建导航树视图
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceQtyTreeView]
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

        DECLARE @UFactoryId CHAR(12) ,
            @UDivisionId CHAR(12);
        SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId
        FROM    SysUser(NOLOCK)
        WHERE   UserId = @I_OrBitUserId;

        DECLARE @ToWorkcenterId CHAR(12)= '';
        DECLARE @FactoryId CHAR(12) = '';
        SELECT  @ToWorkcenterId = ToWorkcenterId, @FactoryId = FactoryId
        FROM    MaterialIssuance(NOLOCK)
        WHERE   MaterialIssuanceID = @I_ParentPKId;
		DECLARE @CheckMoside TABLE
        (moid VARCHAR(12) ,cnt INT , side VARCHAR(5));
	   
		
		SELECT moitemid,SUM(ISNULL(ItemIssuedQty,0)) ItemIssuedQty INTO #tempMoitemid FROM dbo.ProductIssueMOItem 
		WHERE MaterialIssuanceId = @I_ParentPKId GROUP BY moitemid


		--UPDATE b SET b.ItemQtyIssued = a.ItemIssuedQty  FROM #tempMoitemid a
		--  INNER JOIN moitem b ON b.MOItemId =a.MOItemId 

		DROP TABLE #tempMoitemid

        DECLARE @ProductTypeAId CHAR(12)= '';
        SELECT  @ProductTypeAId = ProductTypeSTDID
        FROM    ProductTypeSTD
        WHERE   ProductTypeName = 'A类';

        DECLARE @ProductTypeCId CHAR(12)= '';
        SELECT  @ProductTypeCId = ProductTypeSTDID
        FROM    ProductTypeSTD
        WHERE   ProductTypeName = 'C类';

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
              CreateDate DATETIME,
			  LGORT VARCHAR(10)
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
              IsOK BIT DEFAULT 0,side VARCHAR(5)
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
              SLotNORequesdQty FLOAT
            );

        INSERT  INTO @TempMO ( MOId, ProductId, MOERPStatus, CreateDate )
                SELECT DISTINCT
                        MO.MOId, MO.ProductId, MO.MOERPStatus, MIN(MaterialIssuanceMO.CreateDate)
                FROM    MO (NOLOCK)
                INNER JOIN MaterialIssuanceMO (NOLOCK) ON MO.MOId = MaterialIssuanceMO.MOId
                WHERE   MO.FactoryId = @FactoryId AND MaterialIssuanceId = @I_ParentPKId
                GROUP BY MO.MOId, ProductId, MOERPStatus;
         
		  ---如果是晶显的则增加晶显的仓位
		IF @FactoryId ='FAC1000000TK'
		BEGIN
		    DECLARE @addlgort TABLE(id INT IDENTITY(1,1),Productid VARCHAR(12),Lgort VARCHAR(10),Factoryid VARCHAR(12))
			DECLARE @pkid TABLE(id INT ,pkid VARCHAR(12))
			DECLARE @k INT = 0
            INSERT INTO @addlgort
                    ( Productid,Lgort,Factoryid )            
			SELECT DISTINCT B.ProductId,'3102', 'FAC1000000TK'  FROM @TempMO a
			    INNER JOIN moitem b ON b.moid = a.moid AND b.DeleteFlag <> 'X' AND B.LineSequence <> '0000'
				INNER JOIN Productroot c ON c.DefaultProductId = b.ProductId AND  LEFT(c.ProductName,2) NOT IN('KG','KV')
				LEFT JOIN  dbo.Product_LGORT k ON k.ProductId = b.ProductId AND  k.FactoryId ='FAC1000000TK'
				WHERE k.Product_LGORTId IS NULL
          
		   SELECT @k = MAX(id) FROM @addlgort
		   INSERT INTO @pkid
		      EXEC dbo.SysGetObjectPKIdBatch @ObjectId = '', -- char(12)
		          @ObjectName = N'Product_LGORT', -- nvarchar(100)
		          @RowCount = @k
			INSERT INTO dbo.Product_LGORT
			        ( Product_LGORTId,ProductId,FactoryId,LGORT,CreateDate,DivisionId,modifydate,EnableQty,FixQty,Remarks,PRCTR			        )
			
		      SELECT a.pkid,b.Productid,b.Factoryid,b.Lgort,GETDATE(),NULL,GETDATE(),0,0,'','PC70' FROM @pkid a
			      INNER JOIN @addlgort b ON b.id = a.id                

		end

				
		-- Add by Wang AL 增加已经结算的显示  --  IN ('已结算','已过帐的货物移动','预花费') 
        INSERT  INTO @MOItem ( MOItemId, MOId, LineSequence, ProductId, WareHouseId, ItemRequiredQty, ItemIssuedQty,
                               WHPerson, CreateDate,LGORT )
                SELECT  MOItem.MOItemId, MOItem.MOId, MOItem.LineSequence, MOItem.ProductId, Workcenter.WorkcenterId,
                        MOItem.ItemQtyRequired, MOItem.ItemQtyIssued, Product.WHPerson, MO.CreateDate,MOItem.LGORT
                FROM    MOItem(NOLOCK)
                INNER JOIN @TempMO MO ON MOItem.MOId = MO.MOId AND MOItem.ProductId <> MO.ProductId
                INNER JOIN Product(NOLOCK) ON MOItem.ProductId = Product.ProductId
                INNER JOIN ProductRoot(NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = @FactoryId
                LEFT JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Product_LGORT.LGORT
                WHERE   MOItem.DeleteFlag <> 'X' OR    ISNULL(DENMNG,0) > 0; -- FeedBackQty



	
        IF @I_ParentPKId <> '' AND EXISTS ( SELECT  1
                                            FROM    MaterialIssuance
                                            WHERE   MaterialIssuanceID = @I_ParentPKId AND ISNULL(Sequence, '') <> '' ) --当SaveData执行完成后刷新单行时执行
        BEGIN
		
		
		   INSERT  INTO @MOItemSMT ( MOItemId, LineSequence, WareHouseId, MOId, ProductId, ItemRequiredQty, ItemIssuedQty,
                                  IsCompete, WHPerson, CreateDate, SMTMountItemId, SLotNO, SLotNORequesdQty,Side )
                EXEC TxnBase_CheckProductIssueSMTMount
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                    @I_LanguageId = @I_LanguageId ,                         -- char(1)
                    @I_PlugInCommand = @I_PlugInCommand ,                      -- varchar(5)
                    @I_OrBitUserId = @I_OrBitUserId ,                        -- char(12)
                    @I_OrBitUserName = @I_OrBitUserName ,                     -- nvarchar(100)
                    @I_ResourceId = @I_ResourceId ,                         -- char(12)
                    @I_ResourceName = @I_ResourceName ,                      -- nvarchar(100)
                    @FactoryId = @FactoryId ,                            -- char(12)
                    @ProductIssutId = @I_ParentPKId ,                       -- char(12)
                    @WorkCenterId = @ToWorkcenterId ,                         -- char(12)
                    @ProductTypeSTDId =  @ProductTypeCId;                       -- char(12)

   
		  



		   --IF @I_ParentPKId ='MTLC00001LCT'
		   --BEGIN
		   --    PRINT RTRIM(@Factoryid) +'/'+ RTRIM(@I_ParentPKId) + '/'+ RTRIM(@ToWorkcenterId) + '/'+ @ProductTypeCId
     --         SELECT *FROM @MOItemSMT a
			  --  INNER JOIN productroot b ON b.DefaultProductId = a.ProductId
	    --      RETURN 0

		   --end
            INSERT  INTO @CheckMoside ( moid, cnt )
               SELECT  MOId, COUNT(1)   FROM  dbo.MaterialIssuanceMO
                 WHERE   MaterialIssuanceId = @I_ParentPKId
                 GROUP BY MOId; 

		  --增加替代料        raoym 20240725
		--INSERT  INTO @MOItemSMT ( MOItemId, LineSequence, WareHouseId, MOId, ProductId, ItemRequiredQty, ItemIssuedQty,
  --                                IsCompete, WHPerson, CreateDate, SMTMountItemId, SLotNO, SLotNORequesdQty, side )
  --          SELECT DISTINCT
  --                  c.MOItemId, a.LineSequence, a.WareHouseId, a.MOId, b.ProductId, c.ItemQtyRequired, c.ItemQtyIssued,
  --                  0, a.WHPerson, a.CreateDate, a.SMTMountItemId, a.SLotNO, c.ItemQtyRequired, a.side
  --          FROM    @MOItemSMT a
  --          INNER JOIN dbo.SMTMountItemReplace b ON b.SMTMountItemId = a.SMTMountItemId
  --          INNER JOIN MOItem c ON c.MOId = a.MOId AND c.ProductId = b.ProductId AND c.ItemQtyRequired > 0 
		--	AND ISNULL(c.DeleteFlag,'')=''
			

			

		-- 新增需求数为零，已发数大于零
            INSERT  INTO @MOItemSMT ( MOItemId, LineSequence, WareHouseId, MOId, ProductId, ItemRequiredQty,
                                      ItemIssuedQty, IsCompete, WHPerson, CreateDate, SMTMountItemId, SLotNO,
                                      SLotNORequesdQty, SLotNOIssueQty, IsOK )
                    SELECT  MOItem.MOItemId, MOItem.LineSequence, Workcenter.WorkcenterId, MOItem.MOId,
                            Product.ProductId, dbo.MOItem.ItemQtyRequired, dbo.MOItem.ItemQtyIssued, 0,
                            dbo.Product.WHPerson, dbo.MOItem.CreateDate, '' AS SMTMountItemId, '' AS SLotNO,
                            dbo.MOItem.ItemQtyRequired AS SLotNORequesdQty,
                            dbo.MOItem.ItemQtyRequired - dbo.MOItem.ItemQtyIssued AS SLotNOIssueQty, 0
                    FROM    @TempMO TA
                    INNER JOIN dbo.MOItem ON MOItem.MOId = TA.MOId
                    INNER JOIN dbo.Product ON dbo.Product.ProductId = dbo.MOItem.ProductId
                    INNER JOIN dbo.ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
                    INNER JOIN dbo.Workcenter ON Workcenter.WorkcenterName = dbo.MOItem.LGORT
                    WHERE   ISNULL(dbo.MOItem.ItemQtyRequired, 0) = 0 AND ISNULL(dbo.MOItem.DeleteFlag, '') = '' 
						AND ISNULL(MOItem.ItemQtyIssued,0) > 0 AND dbo.Product.ProductTypeSTDID = @ProductTypeCId 
						--AND Product_LGORT.FactoryId = @FactoryId;
		 
		 --SELECT *FROM @MOItemSMT a
			--    INNER JOIN productroot b ON b.DefaultProductId = a.ProductId
			--	WHERE b.ProductName ='30751031AF1'

            INSERT  INTO @MOItemTable ( MOName, MOItemId, LineSequence, ProductTypeName, ProductName, ProductDescription,
                                        ItemRequiredQty, ItemIssuedQty, 剩余数量, LGORT, WHPerson, CreateDate, SLotNO,
                                        SLotNORequesdQty )
                    SELECT  MO.MOName, MI.MOItemId, MI.LineSequence, ProductTypeName, ProductName, ProductDescription,
                            CAST(ISNULL(MI.ItemRequiredQty, 0) AS INT), CAST(SUM(ISNULL(MI.ItemIssuedQty, 0)) AS FLOAT),
                            CAST(ISNULL(MI.ItemRequiredQty, 0) - ISNULL(MI.ItemIssuedQty, 0) AS INT) AS '剩余数量', --RequiredQty ,
                            Product_LGORT.LGORT,--'','','',0
                            ISNULL(MI.WHPerson, ''), MAX(ISNULL(MI.CreateDate, '')), ISNULL(SML.SLotNO, ''),
                            CAST(ISNULL(SML.SLotNORequesdQty, 0) AS INT) AS SLotNORequesdQty
                    FROM    @MOItem MI
                    INNER JOIN @MOItemSMT SML ON ISNULL(SML.MOItemId, '') = MI.MOItemId
                    INNER JOIN dbo.MO (NOLOCK) ON MO.MOId = MI.MOId
                    INNER JOIN Product (NOLOCK) ON MI.ProductId = Product.ProductId
                    INNER JOIN ProductRoot (NOLOCK) ON Product.ProductRootId = ProductRoot.ProductRootId
                    LEFT JOIN Product_LGORT(NOLOCK) ON Product_LGORT.ProductId = Product.ProductId
					 AND Product_LGORT.FactoryId = @FactoryId --AND Product_LGORT.LGORT =MI.Lgort  
                    INNER JOIN ProductTypeSTD (NOLOCK) ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
					GROUP BY  MO.MOName, MI.MOItemId, MI.LineSequence, ProductTypeName, ProductName, ProductDescription,
                            MI.ItemRequiredQty ,Product_LGORT.LGORT,MI.WHPerson,SML.SLotNO,SML.SLotNORequesdQty,
							CAST(ISNULL(MI.ItemRequiredQty, 0) - ISNULL(MI.ItemIssuedQty, 0) AS INT)
                    ORDER BY ProductName;

			--SELECT * FROM @MOItemTable WHERE ProductName ='30751031AF1'

			DECLARE @Matiss TABLE(Moname VARCHAR(20),moitemid VARCHAR(12),LineSequence VARCHAR(50),ProductTypeName VARCHAR(50),ProductName varchar(50),
			      ProductDescription NVARCHAR(200),MOBOMQty DECIMAL(18,4),SMTMountQty DECIMAL(18,4),IssuedQty DECIMAL(18,4),ItemIssuedQty DECIMAL(18,4),
				  Remainqty DECIMAL(18,4),Lgort VARCHAR(50),WHPerson VARCHAR(50),[站位/数量] VARCHAR(500),OtherIssuedqty DECIMAL(18,4))
         

		 INSERT INTO @Matiss
		         ( Moname,moitemid,LineSequence,ProductTypeName,ProductName,ProductDescription,
                  MOBOMQty,SMTMountQty,IssuedQty,ItemIssuedQty,Remainqty,Lgort,WHPerson,[站位/数量])
		
            SELECT  MOName, a.MOItemId, a.LineSequence, ProductTypeName, ProductName, ProductDescription,
                    ISNULL(a.ItemRequiredQty, 0) AS MOBOMQty, ISNULL(SUM(SLotNORequesdQty), 0) AS SMTMountQty,
                    ISNULL(CONVERT(FLOAT, (
                                            SELECT  SUM(ISNULL(ProductIssueMOItem.ItemIssuedQty, 0))
                                            FROM    ProductIssueMOItem
                                            WHERE   ProductIssueMOItem.MOItemId = a.MOItemId AND ProductIssueMOItem.MaterialIssuanceId = @I_ParentPKId
                                          )), 0) AS IssuedQty, ISNULL(a.ItemIssuedQty, 0) AS ItemIssuedQty, 剩余数量, LGORT,
                    WHPerson,
                    [站位/数量] = STUFF((
                                      SELECT    '；' + CONVERT (VARCHAR, SLotNO + '/' + CAST(SLotNORequesdQty AS NVARCHAR(50)))
                                      FROM      @MOItemTable b
                                      WHERE     a.MOName = b.MOName AND a.MOItemId = b.MOItemId AND a.LineSequence = b.LineSequence AND a.ProductTypeName = b.ProductTypeName AND a.ProductName = b.ProductName AND a.ProductDescription = b.ProductDescription AND a.ItemRequiredQty = b.ItemRequiredQty AND a.ItemIssuedQty = b.ItemIssuedQty AND a.剩余数量 = b.剩余数量 AND a.LGORT = b.LGORT AND a.WHPerson = b.WHPerson
                                    FOR
                                      XML PATH('')
                                    ), 1, 1, '')  
            FROM    @MOItemTable a
		--left join ProductIssueMOItem on ProductIssueMOItem.MOItemId=a.MOItemId and ProductIssueMOItem.MaterialIssuanceId=@I_ParentPKId
            GROUP BY a.MOName, a.MOItemId, a.LineSequence, a.ProductTypeName, a.ProductName, a.ProductDescription,
                    a.ItemRequiredQty, a.ItemIssuedQty, 剩余数量, a.LGORT, a.WHPerson

            

			UPDATE a SET a.ItemIssuedQty = b.ItemIssuedQty,OtherIssuedqty= b.OtherIssuedqty FROM @Matiss a
			   INNER JOIN (SELECT t2.moitemid,SUM(t2.ItemIssuedQty)AS ItemIssuedQty,
			   SUM(IIF(t2.MaterialIssuanceId <>@I_ParentPKId,t2.ItemIssuedQty,0))  AS OtherIssuedqty  FROM @Matiss t1
			      INNER JOIN dbo.ProductIssueMOItem t2 ON t2.MOItemId = t1.moitemid GROUP BY t2.MOItemId) b ON b.MOItemId = a.moitemid

		    UPDATE @Matiss SET Remainqty = MOBOMQty - ItemIssuedQty 

			SELECT Moname,moitemid,LineSequence,ProductTypeName,ProductName,ProductDescription,
              MOBOMQty AS MOBOMQty ,
				CAST(SMTMountQty AS FLOAT) SMTMountQty ,CAST(IssuedQty AS FLOAT) Issuedqty ,
				  CAST(OtherIssuedqty AS FLOAT) AS '其它单出库',
				  CAST(ItemIssuedQty AS FLOAT) AS ItemIssuedQty ,IIF(CAST(Remainqty AS FLOAT) < 0,0,CAST(Remainqty AS FLOAT) ) AS Remainqty,
				   Lgort,WHPerson, CAST(IIF(Remainqty < 0,ABS(Remainqty),0) AS FLOAT) AS '超发数量',[站位/数量] FROM @Matiss

            RETURN 0;
        END;

    END TRY
    BEGIN CATCH

        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
    RETURN 0;
END;















