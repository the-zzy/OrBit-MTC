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
CREATE PROCEDURE dbo.WW_AGVinventoryQtyTreeView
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
	--SELECT CellName,MAX(AGVTaskInstructItemId) id  INTO #Tasklit 
 --                      FROM dbo.AGVTaskInstructItem  WHERE  ISNULL(IsAGVMoveCell,0) <> 1
 --                   GROUP BY CellName
 --   DECLARE @ErrorCellname TABLE(cellname VARCHAR(30),ErrorMessage NVARCHAR(500))
	--INSERT INTO @ErrorCellname
	--        ( cellname, ErrorMessage )
	-- SELECT DISTINCT a.CellName,b.Message FROM #Tasklit a
	--    INNER JOIN dbo.AGVTaskInstructItem b ON b.AGVTaskInstructItemId =a.id
    CREATE TABLE #AgvStockList
        (
          cellname NVARCHAR(50) ,
          状态 NVARCHAR(30) ,
          boxsn VARCHAR(50) ,
          ProductionDateCode VARCHAR(30) ,
          productname VARCHAR(40) ,
          lotqty FLOAT ,
          WHPerson VARCHAR(20) ,
          储位类别 NVARCHAR(30) ,
          使用状态 NVARCHAR(50) ,
          占用状态 NVARCHAR(20) ,
          Locktime NVARCHAR(30) ,
          VendorDeliveryName NVARCHAR(50) ,
          LineSequence VARCHAR(20) ,
          VendorName VARCHAR(30) ,
          ProductDescription NVARCHAR(500) ,
          CellDescription NVARCHAR(200) ,
          ErrorMessage NVARCHAR(500) ,
          Boxtype VARCHAR(1) ,
          Vendordeliveryitemid VARCHAR(12)
        );
    CREATE INDEX idx_product ON #AgvStockList(productname);
    CREATE INDEX idx_Vendordeliveryitemid ON #AgvStockList(Vendordeliveryitemid);
    CREATE INDEX idx_boxsn ON #AgvStockList(boxsn);
    BEGIN TRY

        INSERT  INTO #AgvStockList ( cellname, 状态, boxsn, ProductionDateCode, productname, lotqty, WHPerson, 储位类别, 使用状态,
                                     占用状态, Locktime, VendorDeliveryName, LineSequence, VendorName, ProductDescription,
                                     CellDescription, Boxtype )
                SELECT  A.CellName AS '储位',
                        CASE WHEN A.IsActivity = 0 AND A.Lock = 0 AND ISNULL(c.CellName, '') <> '' THEN '已上架 '
                             WHEN A.IsActivity = 0 AND A.Lock = 0 AND ISNULL(c.CellName, '') = '' THEN '未放货但状态为不可用'
                             WHEN A.IsActivity = 0 AND A.Lock = 1 AND ISNULL(c.CellName, '') <> '' THEN 'AGV下架锁定中'
                             WHEN A.IsActivity = 1 AND ISNULL(c.CellName, '') <> '' THEN '系统异常(已上架但库位不可用)'
                             WHEN A.Lock = 2 THEN '储位异常'
                             WHEN A.IsActivity = 1 AND A.Lock = 0 AND ISNULL(c.CellName, '') = '' THEN '储位空闲'
                             WHEN A.IsActivity = 1 AND A.Lock = 1 AND ISNULL(c.CellName, '') = '' THEN 'AGV上架锁定中'
                             ELSE '系统异常(储位被锁)'
                        END AS '状态', c.BoxSN, MIN(c.ProductionDateCode) AS ProductionDateCode, l.prdname,
                        SUM(c.LotQty) lotqty, l.WHPerson, IIF(A.IsAGVCell = 1, 'AGV储位', '非AGV储位') AS 储位类别,
                        IIF(A.IsActivity = 1, '活动', '非活动') AS '使用状态', IIF(ISNULL(A.Lock, 0) <> 0, '锁定', '') AS '占用状态',
                        A.Locktime, '', '', k.VendorName, l.ProductDescription, A.CellDescription, c.Boxtype
                FROM    dbo.Cell A
                LEFT  JOIN dbo.WW_RMInventory c WITH ( NOLOCK ) ON c.CellName = A.CellName AND c.IsIssueToPickingList = 0
		  -- LEFT JOIN dbo.VendorDeliveryitemlot b WITH(NOLOCK) ON b.lotsn = c.lotsn 
                LEFT JOIN Product l ON l.ProductId = c.ProductId
		  -- LEFT JOIN dbo.VendorDeliveryitem e WITH(NOLOCK) ON e.VendorDeliveryItemId = b.VendorDeliveryItemId
		 --  LEFT JOIN dbo.VendorDelivery d ON d.VendorDeliveryId = e.VendorDeliveryId
                LEFT JOIN Vendor k ON k.VendorId = c.VendorId
		 --  LEFT JOIN @ErrorCellname j ON j.CellName = A.CellName
                WHERE   A.IsAGVCell = 1 -- AND right(a.CellName,2) NOT in ('04','05')	
                GROUP BY A.CellName, A.CellDescription, c.BoxSN, l.prdname, c.CellName, A.IsActivity, A.IsAGVCell,
                        A.Locktime, l.WHPerson, k.VendorName, l.ProductDescription, c.ProductionDateCode, A.Lock,
                        c.Boxtype
                ORDER BY c.CellName DESC;

        UPDATE  a
        SET     a.Vendordeliveryitemid = b.VendorDeliveryItemId
        FROM    #AgvStockList a
        INNER JOIN VendorDeliveryItemLot b ON b.BoxSN = a.boxsn; 
    
        DECLARE @AgvStock TABLE
            (
              productname VARCHAR(50) ,
              stockqty DECIMAL(18, 4)
            );
        INSERT  INTO @AgvStock ( productname, stockqty )
                SELECT  productname, SUM(lotqty)
                FROM    #AgvStockList
                GROUP BY productname;

        SELECT DISTINCT
                a.cellname AS 储位, a.状态, a.boxsn, a.Boxtype, a.ProductionDateCode, a.productname,
                CAST(a.lotqty AS FLOAT) AS '装箱数量', CAST(b.stockqty AS FLOAT) AS '汇总数量', a.WHPerson, a.储位类别, a.使用状态,
                a.占用状态, a.Locktime, j.VendorDeliveryName, l.LineSequence, a.VendorName, a.ProductDescription,
                a.ErrorMessage, a.CellDescription
        FROM    #AgvStockList a
        LEFT JOIN @AgvStock b ON b.productname = a.productname
        LEFT JOIN dbo.VendorDeliveryItem l WITH ( NOLOCK ) ON l.VendorDeliveryItemId = a.Vendordeliveryitemid
        LEFT JOIN dbo.VendorDelivery j WITH ( NOLOCK ) ON j.VendorDeliveryId = l.VendorDeliveryId;

        DROP TABLE #AgvStockList;

       
    END TRY
    BEGIN CATCH
        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
    RETURN 0;
END;



 







