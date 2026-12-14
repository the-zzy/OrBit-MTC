
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为PO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[MIPOItemTreeView]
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
    DECLARE @PageMode CHAR(1); --翻页模式 0-首次执行,1-下翻一页,2-上翻一页,3-刷新当前页,4-针对子导航树的处理，5-末页
    DECLARE @TopId CHAR(12);   --由前台返回的首行PKID
    DECLARE @EndId CHAR(12);   --由前台反回的末行PKID

    SET @PageMode = SUBSTRING(@I_FiltCondition, 1, 1);
    SET @TopId = SUBSTRING(@I_FiltCondition, 2, 12);
    SET @EndId = SUBSTRING(@I_FiltCondition, 14, 12);

    DECLARE @TempPOItemQtyStart TABLE
        (
          POItemId CHAR(12) ,
          ItemQtyStart DECIMAL(18, 4)
        );

    INSERT  INTO @TempPOItemQtyStart ( POItemId, ItemQtyStart )
            SELECT  POItemId, SUM(ItemQtyStart) AS ItemQtyStart
            FROM    dbo.VendorDeliveryItemPOItem
            WHERE   POId = @I_ParentPKId AND IsCancel = 0
            GROUP BY POItemId;

    UPDATE  a
    SET     a.ItemStartQty = b.startqty + ISNULL(c.ItemQtyStart, 0)
    FROM    POItem a
    INNER JOIN (
                 SELECT POItemId, SUM(ItemQtyDelivery) startqty
                 FROM   dbo.VendorDeliveryItem WITH ( NOLOCK )
                 WHERE  POId = @I_ParentPKId AND DeleteFlag IN ( '', '0' )
                 GROUP BY POItemId
               ) b ON b.POItemId = a.POItemId
    LEFT JOIN @TempPOItemQtyStart c ON c.POItemId = a.POItemId;
	

    IF @I_ParentPKId <> ''
    BEGIN

	---------------------raoym 如果料号不有更新，刚自动刷新 2023-08-22--------------------------------------------------
        IF EXISTS ( SELECT  1
                    FROM    dbo.POItem
                    WHERE   POId = @I_ParentPKId AND ProductId = 'lossprod' )
        BEGIN
            UPDATE  b
            SET     b.ProductId = a.ProductId
            FROM    dbo.POItem b
            INNER JOIN dbo.MIPOProduct a ON b.Vendor_ProductKey = a.Vendor_ProductKey
            WHERE   b.POId = @I_ParentPKId AND b.ProductId = 'lossprod';
        END;
		-----------------------------------------------------------------------------------------

        SELECT DISTINCT
                POItem.POItemId, POItem.POId, PO.POName, POItem.ItemSequence AS ItemSequence, POItem.ProductId,
                Product.prdname AS '兆驰料号', c.Vendor_ProductKey AS '客户料号', 
			--UOM.UOMName AS PurchaseUOM, 
                CONVERT(FLOAT, POItem.ItemQtyRequired) AS ItemQtyRequired,
                CONVERT(FLOAT, ( POItem.ItemQtyRequired - POItem.ItemStartQty )) AS NStartedQty,
                CONVERT(FLOAT, POItem.ItemQtyReceived) AS ItemQtyReceived,
                CONVERT(FLOAT, POItem.ItemQtyRejected) AS ItemQtyRejected, POItem.POItemStatus,
                Product.ProductDescription AS '兆驰料号描述', c.Vendor_ProductDesc AS '客户料号描述'
        FROM    POItem
        INNER JOIN PO ON PO.POId = POItem.POId
        LEFT JOIN dbo.MIPOProduct c ON c.Vendor_ProductKey = POItem.Vendor_ProductKey
        LEFT  JOIN Product ON Product.ProductId = POItem.ProductId
        WHERE   POItem.POId = @I_ParentPKId AND ISNULL(POItem.DeleteFlag, '') IN ( '0', '' )
        ORDER BY POItem.ItemSequence ASC;

        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  POItem.POItemId, POItem.POId, PO.POName, POItem.ItemSequence AS ItemSequence, POItem.ProductId,
                Product.prdname AS '兆驰料号', c.Vendor_ProductKey AS '客户料号', UOM.UOMName AS PurchaseUOM,
                CONVERT(FLOAT, POItem.ItemQtyRequired) AS ItemQtyRequired,
                CONVERT(FLOAT, POItem.ItemQtyRequired - POItem.ItemStartQty) + CONVERT(FLOAT, rejectedqty) AS NStartedQty,
                CONVERT(FLOAT, ISNULL(POItem.ItemQtyReceived, 0)) AS ItemQtyReceived,
                CONVERT(FLOAT, ISNULL(rejectedqty, 0)) AS ItemQtyRejected, POItem.POItemStatus,
                Product.ProductDescription AS '兆驰料号描述', c.Vendor_ProductDesc AS '客户料号描述'
        FROM    POItem
        INNER JOIN PO ON PO.POId = POItem.POId
        LEFT JOIN dbo.MIPOProduct c ON c.Vendor_ProductKey = POItem.Vendor_ProductKey
        LEFT  JOIN Product ON Product.ProductId = POItem.ProductId
        LEFT  JOIN UOM ON UOM.UOMId = Product.PurchaseUOMId
        LEFT JOIN (
                    SELECT  SUM(CASE WHEN a.IsSpare = 0 THEN a.LotQty
                                     ELSE 0
                                END) AS StartedQty, SUM(CASE WHEN a.IsSpare = 1 THEN a.LotQty
                                                             ELSE 0
                                                        END) AS SpareQty, a.POItemId
                    FROM    VendorDeliveryItemLot a
                    WHERE   a.POId = @I_ParentPKId AND a.IsCancel = 0
                    GROUP BY a.POItemId
                  ) AS t2 ON ( t2.POItemId = POItem.POItemId )
        LEFT JOIN (
                    SELECT  SUM(ItemQtyRejected) AS rejectedqty, POItemId
                    FROM    VendorDeliveryItem
                    WHERE   POId = @I_ParentPKId
                    GROUP BY POItemId
                  ) AS t3 ON ( t3.POItemId = POItem.POItemId )
        WHERE   POItem.POItemId = @I_PKId AND ISNULL(POItem.DeleteFlag, '') IN ( '0', '' )
        ORDER BY POItem.ItemSequence;

        RETURN 0;
    END;
	 -- 第一页
    IF @PageMode = '0'
    BEGIN  

        SELECT TOP 1000
                PO.POId, POItem.POItemId, PO.POName, POItem.ItemSequence AS ItemSequence, POItem.ProductId,
                c.Vendor_ProductKey AS ProductName, c.Vendor_ProductDesc ProductDescription, UOM.UOMName AS PurchaseUOM,
                POItem.ItemQtyRequired, POItem.ItemQtyReceived, POItem.ItemQtyRejected, POItem.DateRequired,
                POItem.POItemStatus
        FROM    PO
        INNER JOIN POItem ON ( POItem.POId = PO.POId )
        LEFT   JOIN UOM ON UOM.UOMId = POItem.PurchaseUOMId
        LEFT   JOIN Product ON Product.ProductId = POItem.ProductId
        LEFT JOIN dbo.MIPOProduct c ON c.ProductId = Product.ProductId
        WHERE   ISNULL(POItem.POItemId, '') <> '' AND ItemQtyRequired + ItemQtyRejected - ItemQtyReceived > 0 AND POStatus = '已审批'
        ORDER BY POItem.ItemSequence; 
        RETURN 0;
    END;
	-- 下一页
    IF @PageMode = '1'
    BEGIN  

        SELECT TOP 1000
                PO.POId, POItem.POItemId, PO.POName, POItem.ItemSequence AS ItemSequence, POItem.ProductId,
                c.Vendor_ProductKey AS ProductName, c.Vendor_ProductDesc ProductDescription, UOM.UOMName AS PurchaseUOM,
                POItem.ItemQtyRequired, POItem.ItemQtyReceived, POItem.ItemQtyRejected, POItem.DateRequired,
                POItem.POItemStatus
        FROM    PO
        INNER JOIN POItem ON ( POItem.POId = PO.POId )
        LEFT  JOIN UOM ON UOM.UOMId = POItem.PurchaseUOMId
        LEFT  JOIN Product ON Product.ProductId = POItem.ProductId
        LEFT JOIN dbo.MIPOProduct c ON c.ProductId = Product.ProductId
        WHERE   PO.POId > @EndId AND ISNULL(POItem.POItemId, '') <> '' AND ItemQtyRequired + ItemQtyRejected - ItemQtyReceived > 0 AND POStatus = '已审批'
        ORDER BY POItem.ItemSequence; 
        RETURN 0;
    END;

	--上一页
    IF @PageMode = '2'
    BEGIN  
        SELECT  *
        FROM    (
                  SELECT TOP 1000
                            PO.POId, POItem.POItemId, PO.POName, POItem.ItemSequence AS ItemSequence, POItem.ProductId,
                            c.Vendor_ProductKey AS ProductName, c.Vendor_ProductDesc ProductDescription,
                            UOM.UOMName AS PurchaseUOM, POItem.ItemQtyRequired, POItem.ItemQtyReceived,
                            POItem.ItemQtyRejected, POItem.DateRequired, POItem.POItemStatus
                  FROM      PO
                  INNER JOIN POItem ON ( POItem.POId = PO.POId )
                  LEFT  JOIN UOM ON UOM.UOMId = POItem.PurchaseUOMId
                  LEFT  JOIN Product ON Product.ProductId = POItem.ProductId
                  LEFT JOIN dbo.MIPOProduct c ON c.ProductId = Product.ProductId
                  WHERE     PO.POId > @EndId AND ISNULL(POItem.POItemId, '') <> '' AND ItemQtyRequired + ItemQtyRejected - ItemQtyReceived > 0 AND POStatus = '已审批'
                  ORDER BY  POItem.ItemSequence
                ) AS xTable
        ORDER BY POId;
        RETURN 0;
    END;

	-- 未一页
    IF @PageMode = '5'
    BEGIN  
        SELECT  *
        FROM    (
                  SELECT TOP 1000
                            PO.POId, POItem.POItemId, PO.POName, POItem.ItemSequence AS ItemSequence, POItem.ProductId,
                            c.Vendor_ProductKey AS ProductName, c.Vendor_ProductDesc ProductDescription,
                            UOM.UOMName AS PurchaseUOM, POItem.ItemQtyRequired, POItem.ItemQtyReceived,
                            POItem.ItemQtyRejected, POItem.DateRequired, POItem.POItemStatus
                  FROM      PO
                  INNER JOIN POItem ON ( POItem.POId = PO.POId )
                  LEFT  JOIN UOM ON UOM.UOMId = POItem.PurchaseUOMId
                  LEFT  JOIN Product ON Product.ProductId = POItem.ProductId
                  LEFT JOIN dbo.MIPOProduct c ON c.ProductId = Product.ProductId
                  WHERE     PO.POId < @TopId AND ISNULL(POItem.POItemId, '') <> '' AND ItemQtyRequired + ItemQtyRejected - ItemQtyReceived > 0 AND POStatus = '已审批'
                  ORDER BY  POItem.ItemSequence
                ) AS xTable
        ORDER BY POId;
        RETURN 0;
    END;
    SELECT TOP 1000
            PO.POId, POItem.POItemId, PO.POName, POItem.ItemSequence AS ItemSequence, POItem.ProductId,
            c.Vendor_ProductKey AS ProductName, c.Vendor_ProductDesc ProductDescription, UOM.UOMName AS PurchaseUOM,
            POItem.ItemQtyRequired, POItem.ItemQtyReceived, POItem.ItemQtyRejected, POItem.DateRequired,
            POItem.POItemStatus
    FROM    PO
    INNER JOIN POItem ON ( POItem.POId = PO.POId )
    LEFT JOIN UOM ON UOM.UOMId = POItem.PurchaseUOMId
    LEFT JOIN dbo.MIPOProduct c ON c.Vendor_ProductKey = POItem.Vendor_ProductKey
    LEFT  JOIN Product ON Product.ProductId = c.ProductId
    WHERE   PO.POId >= @TopId AND ISNULL(POItem.POItemId, '') <> '' AND ItemQtyRequired + ItemQtyRejected - ItemQtyReceived > 0 AND POStatus = '已审批'
    ORDER BY POItem.ItemSequence; 
    RETURN 0;

END;







