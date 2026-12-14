
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2017-03-27>
-- Description:	为DeliveryOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MesDeliveryOrderlcdTreeView]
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
    DECLARE @currdate DATETIME= NULL;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView


    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
		
        IF @I_PlugInCommand = 'DLCS'
        BEGIN
            SELECT  DeliveryOrder.DeliveryOrderId, DeliveryOrder.DeliveryOrderName AS SAPDOName,
                    DeliveryOrderItem.CustomerOrder, Product.prdname AS productname, Product.ProductDescription,
                    SUM(DeliveryOrderItem.DeliveryQty) AS deliveryqty,
                    CONVERT(CHAR, DeliveryOrderItem.ModifyDate, 23) AS '交货日期', DeliveryOrderItem.LGORT,
                    CASE DeliveryOrder.DeliveryOrderStatus
                      WHEN '00' THEN '新建'
                      WHEN '10' THEN '新建'
                      WHEN '20' THEN '已确认'
                      WHEN '30' THEN '同步成功'
                      WHEN '40' THEN '同步失败'
                      WHEN '50' THEN '入库完成'
                    END MESStatus, DeliveryOrderItem.CustomerOrder, DeliveryOrder.DeliveryStatus AS SAPStatus
            FROM    DeliveryOrder WITH ( NOLOCK )
            INNER JOIN DeliveryOrderItem WITH ( NOLOCK ) ON DeliveryOrderItem.DeliveryOrderId = DeliveryOrder.DeliveryOrderId
            LEFT JOIN Product WITH ( NOLOCK ) ON ( Product.ProductId = DeliveryOrderItem.ProductId )
            WHERE   DeliveryOrder.DeliveryOrderId = @I_PKId 
			--AND  DeliveryOrderName NOT LIKE '3%' AND ( Product.prdname LIKE '513%' OR Product.prdname LIKE '[P^K^D^N]513%' ) 
			--AND  ISNULL(DeliveryOrder.DeleteFlag, '') <> 'X' AND CType = '1' 
            GROUP BY DeliveryOrder.DeliveryOrderId, Product.prdname, ProductDescription, DeliveryOrderItem.CustomerOrder,
                    CONVERT(CHAR, DeliveryOrderItem.ModifyDate, 23), DeliveryOrderItem.LGORT,
                    DeliveryOrder.DeliveryOrderStatus, DeliveryOrder.DeliveryOrderName, DeliveryOrder.DeliveryStatus
            ORDER BY DeliveryOrder.DeliveryOrderName DESC; 
        END;
        ELSE
        BEGIN
            SELECT  DeliveryOrder.DeliveryOrderId, DeliveryOrder.DeliveryOrderName AS SAPDOName,
                    DeliveryOrderItem.CustomerOrder, Product.prdname AS productname, Product.ProductDescription,
                    SUM(DeliveryOrderItem.DeliveryQty) AS deliveryqty,
                    CONVERT(CHAR, DeliveryOrderItem.ModifyDate, 23) AS '交货日期', DeliveryOrderItem.LGORT,
                    CASE DeliveryOrder.DeliveryOrderStatus
                      WHEN '00' THEN '新建'
                      WHEN '10' THEN '新建'
                      WHEN '20' THEN '已确认'
                      WHEN '30' THEN '同步成功'
                      WHEN '40' THEN '同步失败'
                      WHEN '50' THEN '入库完成'
                    END MESStatus, DeliveryOrderItem.CustomerOrder, DeliveryOrder.DeliveryStatus AS SAPStatus
            FROM    DeliveryOrder WITH ( NOLOCK )
            INNER JOIN DeliveryOrderItem WITH ( NOLOCK ) ON DeliveryOrderItem.DeliveryOrderId = DeliveryOrder.DeliveryOrderId
            LEFT JOIN Product WITH ( NOLOCK ) ON ( Product.ProductId = DeliveryOrderItem.ProductId )
            WHERE   DeliveryOrder.DeliveryOrderId = @I_PKId 
			--AND ISNULL(DeliveryOrder.DeleteFlag, '') <> 'X' AND CType = '1' AND DeliveryOrderName NOT LIKE '3%' AND (
   --                                                                                                     Product.prdname LIKE '316%' OR Product.prdname LIKE '[P^K^D^N]316%'
   --                                                                                                     ) 
            GROUP BY DeliveryOrder.DeliveryOrderId, Product.prdname, ProductDescription, DeliveryOrderItem.CustomerOrder,
                    CONVERT(CHAR, DeliveryOrderItem.ModifyDate, 23), DeliveryOrderItem.LGORT,
                    DeliveryOrder.DeliveryOrderStatus, DeliveryOrder.DeliveryOrderName, DeliveryOrder.DeliveryStatus
            ORDER BY DeliveryOrder.DeliveryOrderName DESC; 

        END;

        RETURN 0;
    END;

	--向前台返回所有的数据时执行
	--SET @currdate = GETDATE() - 300
	 
	
    SELECT DISTINCT
            b.DeliveryOrderId, c.LGORT, CONVERT(CHAR, b.ModifyDate, 23) AS 交货日期, b.DeliveryOrderStatus,
            b.DeliveryOrderName, c.ProductId, b.AffirmUserId, b.DeleteFlag, b.CType, b.SAPMessage, c.CustomerOrder
    INTO    #temdelivery
    FROM    dbo.DeliveryOrder b
    INNER JOIN DeliveryOrderItem c ON c.DeliveryOrderId = b.DeliveryOrderId AND ISNULL(c.DeliveryQty, 0) > 0
    WHERE   b.DeliveryOrderName NOT LIKE '3%' AND b.Createdate >= GETDATE() -600;
	 --AND b.CreateDate >= @currdate  

    --CREATE INDEX IDX_Deliveryid ON #temdelivery(DeliveryOrderId);
    --CREATE INDEX IDX_Productid ON #temdelivery(ProductId);
    --CREATE INDEX IDX_AffirmUserId ON #temdelivery(AffirmUserId);
    --CREATE INDEX IDX_CTYPE ON #temdelivery(CType);
    --CREATE INDEX IDX_DELIVERYNAME ON #temdelivery(DeliveryOrderName);

  --SELECT  b.DeliveryOrderId,b.ProductId,COUNT(b.WW_FGInventoryId) AS orderqty INTO #wwfg FROM #temporderid a
  --         INNER JOIN dbo.WW_FGInventory b ON b.DeliveryOrderId = a.DeliveryOrderId
		--   GROUP BY b.DeliveryOrderId,b.ProductId

    IF @I_PlugInCommand = 'DLCD'
    BEGIN
        SELECT  a.DeliveryOrderId, a.DeliveryOrderName AS SAPDOName, ProductRoot.ProductName AS productname, a.交货日期,
                a.LGORT AS '仓位', CASE a.DeliveryOrderStatus
                                   WHEN '00' THEN '新建'
                                   WHEN '10' THEN '已启动'
                                   WHEN '20' THEN '已确认'
                                   WHEN '30' THEN '已同步'
                                   WHEN '40' THEN '同步失败'
                                   WHEN '50' THEN '入库完成'
                                 END MESStatus, SysUser.UserName, a.CustomerOrder, a.SAPMessage AS SAPStatus,
                CASE a.DeliveryOrderStatus
		   -- WHEN '00' THEN '[RowColor:Y4Z]'
		   -- WHEN '10' THEN '[RowColor:Y4Z]'
                  WHEN '20' THEN '[RowColor:YDZ]'
                  WHEN '30' THEN '[RowColor:YAZ]'
                  WHEN '40' THEN '[RowColor:Y4Z]'
                  WHEN '50' THEN '[RowColor:YEZ]'
                END ColorControlId
        FROM    #temdelivery a ---left join #wwfg b with(nolock) on b.DeliveryOrderId = a.DeliveryOrderId  and b.ProductId = a.ProductId
        LEFT JOIN ProductRoot WITH ( NOLOCK ) ON ( ProductRoot.DefaultProductId = a.ProductId )
        LEFT JOIN SysUser ON SysUser.UserId = a.AffirmUserId
        WHERE   (
                  ProductRoot.ProductName LIKE '316%' OR ProductRoot.ProductName LIKE '[P^K^D^N]316%'
                ) AND a.DeliveryOrderName NOT LIKE '3%' AND ISNULL(a.DeleteFlag, '') <> 'X' AND a.CType = '1'
        ORDER BY a.交货日期 DESC;
    END;
    IF @I_PlugInCommand = 'DLCS'
    BEGIN
        SELECT  a.DeliveryOrderId, a.DeliveryOrderName AS SAPDOName, ProductRoot.ProductName AS productname, a.交货日期,
                a.LGORT AS '仓位', CASE a.DeliveryOrderStatus
                                   WHEN '00' THEN '新建'
                                   WHEN '10' THEN '已启动'
                                   WHEN '20' THEN '已确认'
                                   WHEN '30' THEN '已同步'
                                   WHEN '40' THEN '同步失败'
                                   WHEN '50' THEN '入库完成'
                                 END MESStatus, SysUser.UserName, a.CustomerOrder, a.SAPMessage AS SAPStatus,
                CASE a.DeliveryOrderStatus
		   -- WHEN '00' THEN '[RowColor:Y4Z]'
		   -- WHEN '10' THEN '[RowColor:Y4Z]'
                  WHEN '20' THEN '[RowColor:YDZ]'
                  WHEN '30' THEN '[RowColor:YAZ]'
                  WHEN '40' THEN '[RowColor:Y4Z]'
                  WHEN '50' THEN '[RowColor:YEZ]'
                END ColorControlId
        FROM    #temdelivery a ---left join #wwfg b with(nolock) on b.DeliveryOrderId = a.DeliveryOrderId  and b.ProductId = a.ProductId
        LEFT JOIN ProductRoot WITH ( NOLOCK ) ON ( ProductRoot.DefaultProductId = a.ProductId )
        LEFT JOIN SysUser ON SysUser.UserId = a.AffirmUserId
        WHERE   (
                  ProductRoot.ProductName LIKE '513%' OR ProductRoot.ProductName LIKE '[P^K^D^N]513%'
                ) AND a.DeliveryOrderName NOT LIKE '3%' AND ISNULL(a.DeleteFlag, '') <> 'X' AND a.CType = '1'
        ORDER BY a.交货日期 DESC;

    END;
    IF @I_PlugInCommand = 'DLCL'
    BEGIN
        SELECT 
	    DISTINCT
                a.DeliveryOrderId, a.DeliveryOrderName AS SAPDOName,
	--	productroot.ProductName as productname,
                a.交货日期, a.LGORT AS '仓位', CASE a.DeliveryOrderStatus
                                           WHEN '00' THEN '新建'
                                           WHEN '10' THEN '已启动'
                                           WHEN '20' THEN '已确认'
                                           WHEN '30' THEN '已同步'
                                           WHEN '40' THEN '同步失败'
                                           WHEN '50' THEN '入库完成'
                                         END MESStatus, SysUser.UserName, a.CustomerOrder, a.SAPMessage AS SAPStatus,
                CASE a.DeliveryOrderStatus
		   -- WHEN '00' THEN '[RowColor:Y4Z]'
		   -- WHEN '10' THEN '[RowColor:Y4Z]'
                  WHEN '20' THEN '[RowColor:YDZ]'
                  WHEN '30' THEN '[RowColor:YAZ]'
                  WHEN '40' THEN '[RowColor:Y4Z]'
                  WHEN '50' THEN '[RowColor:YEZ]'
                END ColorControlId
        FROM    #temdelivery a ---left join #wwfg b with(nolock) on b.DeliveryOrderId = a.DeliveryOrderId  and b.ProductId = a.ProductId
        LEFT JOIN ProductRoot WITH ( NOLOCK ) ON ( ProductRoot.DefaultProductId = a.ProductId )
        LEFT JOIN SysUser ON SysUser.UserId = a.AffirmUserId
        WHERE   (
                  ProductRoot.ProductName LIKE '532%' OR ProductRoot.ProductName LIKE '[P^K^D^N]532%'
                ) AND a.DeliveryOrderName NOT LIKE '3%' AND ISNULL(a.DeleteFlag, '') <> 'X' AND a.CType = '1'
        ORDER BY a.交货日期 DESC;

    END;

    DROP TABLE #temdelivery;
	--DROP TABLE #temporderid
	--DROP TABLE #wwfg


    RETURN 0;


END;







