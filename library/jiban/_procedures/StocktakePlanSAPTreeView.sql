-- =============================================
-- Author:		<Larry>
-- Create date: <2020-06-19>
-- Description:	为StocktakePlanSAP创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakePlanSAPTreeView]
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

    DECLARE @CreateDate DATETIME= NULL;

    DECLARE @Product_Table TABLE
        (
          ID INT IDENTITY(1, 1) ,
          ProductId CHAR(12)
        );

    DECLARE @Product_Table1 TABLE
        (
          ID INT IDENTITY(1, 1) ,
          ProductId CHAR(12) ,
          ItemIssuedQty FLOAT
        );

    SELECT  @CreateDate = CreateDate
    FROM    dbo.InventoryCheck
    WHERE   InventoryCheck.InventoryCheckId = @I_ParentPKId;

	-- 查找盘点单下所有物料数据
    INSERT  INTO @Product_Table ( ProductId )
            SELECT DISTINCT
                    productid
            FROM    dbo.InventoryCheckItem
            WHERE   InventoryCheckId = @I_ParentPKId;

			INSERT INTO @Product_Table1 (ProductId, ItemIssuedQty)
			SELECT 
				pim.ProductId, 
				ISNULL(SUM(pim.ItemIssuedQty), 0) AS ItemIssuedQty
			FROM dbo.ProductIssueMOItem AS pim WITH (NOLOCK)
			INNER JOIN @Product_Table AS ta 
				ON ta.ProductId = pim.ProductId
			WHERE 
				pim.CreateDate > @CreateDate
				AND (
					-- 条件1：未上传SAP发料数据 (原逻辑推断)
					(ISNULL(pim.MaterialIssuanceId, '') <> '') 
					OR 
					-- 条件2：StockListID 不为空
					(pim.StockListID IS NOT NULL AND pim.StockListID <> '')
				)
				-- 优化 IsOK 的判断，避免对列使用 ISNULL 导致索引失效
				AND (pim.IsOK = 0 OR pim.IsOK IS NULL) 
			GROUP BY pim.ProductId;

	---- 查找盘点单创建日期之后还未上传SAP发料数据 OR ISNULL(StockListID, '') <> ''
 --   INSERT  INTO @Product_Table1 ( ProductId, ItemIssuedQty )
 --           SELECT  ProductIssueMOItem.ProductId, ISNULL(SUM(ProductIssueMOItem.ItemIssuedQty), 0) AS ItemIssuedQty
 --           FROM    @Product_Table AS ta
 --           INNER JOIN ProductIssueMOItem (NOLOCK) ON TA.ProductId = ProductIssueMOItem.ProductId
 --           WHERE  ProductIssueMOItem.CreateDate > @CreateDate AND   ISNULL(MaterialIssuanceId,'')<>'' AND ISNULL(ProductIssueMOItem.IsOK, 0) = 0 
 --           GROUP BY ProductIssueMOItem.ProductId;


 --  INSERT  INTO @Product_Table1 ( ProductId, ItemIssuedQty )
 --           SELECT  ProductIssueMOItem.ProductId, ISNULL(SUM(ProductIssueMOItem.ItemIssuedQty), 0) AS ItemIssuedQty
 --           FROM    dbo.ProductIssueMOItem (NOLOCK)
 --           INNER JOIN @Product_Table AS TA ON TA.ProductId = ProductIssueMOItem.ProductId
 --           WHERE   (
 --                     ISNULL(StockListID, '') <> ''
 --                   ) AND ISNULL(ProductIssueMOItem.IsOK, 0) = 0 AND ProductIssueMOItem.CreateDate > @CreateDate
 --           GROUP BY ProductIssueMOItem.ProductId;
	

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  a.InventoryCheckItemId, a.werks AS Factory, a.znum AS StocktakePlanNumber, a.meins AS UOM,
                a.matnr AS ProductName, a.lgort AS WareHouseName, a.labst AS SAPWWQty, a.Checkqty AS MESWWQty,
                ISNULL(TA.ItemIssuedQty, 0) AS ItemIssuedQty, ISNULL(a.labst, 0) - ISNULL(a.Checkqty, 0) AS '差异数',
                a.FirstQty AS FirstWWQty, a.Secendeqty AS ReplayWWQty, a.SelectQty AS TakeOutWWQty,a.agvstockqty,a.agvcheckqty, P.ProductDescription
        FROM    InventoryCheckItem a ( NOLOCK )
        INNER JOIN Product P ( NOLOCK ) ON P.ProductId = a.productid
        INNER JOIN ProductRoot PR ( NOLOCK ) ON PR.ProductRootId = P.ProductRootId
        LEFT JOIN @Product_Table1 AS TA ON TA.ProductId = a.productid
        WHERE   InventoryCheckItemId = @I_PKId;
        RETURN 0;
    END;


    SELECT  a.InventoryCheckItemId, a.matnr AS ProductName, P.ProductDescription, a.meins AS UOM, a.labst AS SAPWWQty,
            a.Checkqty AS MESWWQty, ISNULL(TA.ItemIssuedQty, 0) AS ItemIssuedQty,
            ISNULL(a.labst, 0) - ISNULL(a.Checkqty, 0) AS '差异数', a.FirstQty AS FirstWWQty, a.Secendeqty AS ReplayWWQty,
            a.SelectQty AS TakeOutWWQty, a.lgort1 AS '1010库存', a.lgort2 AS '1000库存', a.lgort3 AS '1050库存',
			a.AgvStockQty AS'AGV总库存',a.AgvCheckQty AS 'AGV盘点数',
            a.notes AS '1010备注', a.notes1 AS '1000备注', a.notes2 AS '1050备注'
    FROM    InventoryCheckItem a ( NOLOCK )
    INNER JOIN Product P ( NOLOCK ) ON P.ProductId = a.productid
    INNER JOIN ProductRoot PR ( NOLOCK ) ON PR.ProductRootId = P.ProductRootId
    LEFT JOIN @Product_Table1 AS TA ON TA.ProductId = a.productid
    WHERE   InventoryCheckId = @I_ParentPKId;
    RETURN 0;
END;


--SELECT * FROM dbo.InventoryCheck WHERE znum ='1001116654'
--SELECT * FROM dbo.InventoryCheckitem WHERE InventoryCheckId ='INVC0000015J'


