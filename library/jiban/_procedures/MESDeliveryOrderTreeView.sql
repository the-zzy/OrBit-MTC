
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2017-03-27>
-- Description:	为DeliveryOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESDeliveryOrderTreeView]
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
    
				

    DECLARE @CurrDate DATETIME = GETDATE();
    SET @CurrDate = GETDATE() - 10;


    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  DeliveryOrder.DeliveryOrderId, DeliveryOrder.MESDOName,DeliveryOrder.ContainerNumber, UpNumber, DeliveryOrderItem.CustomerOrder,
                ProductRoot.ProductName AS productname, SUM(DeliveryOrderItem.DeliveryQty) AS deliveryqty,
                CONVERT(CHAR, DeliveryOrderItem.ModifyDate, 23) AS '交货日期', DeliveryOrderItem.LGORT,
                CASE DeliveryOrder.DeliveryOrderStatus
                  WHEN '10' THEN '未确认'
                  WHEN '20' THEN '已确认'
                  WHEN '30' THEN '同步成功'
                END MESStatus, DeliveryOrder.DeliveryOrderName AS SAPDOName, DeliveryOrderItem.CustomerOrder,
                DeliveryOrder.DeliveryStatus AS SAPStatus
        FROM    DeliveryOrder WITH ( NOLOCK )
        INNER JOIN DeliveryOrderItem WITH ( NOLOCK ) ON DeliveryOrderItem.DeliveryOrderId = DeliveryOrder.DeliveryOrderId
        --INNER JOIN Product_LGORT WITH ( NOLOCK ) ON Product_LGORT.ProductId = DeliveryOrderItem.ProductId
        INNER JOIN Factory WITH ( NOLOCK ) ON Factory.FactoryId = Deliveryorder.FactoryId
        LEFT JOIN ProductRoot WITH ( NOLOCK ) ON ( ProductRoot.DefaultProductId = DeliveryOrderItem.ProductId )
        WHERE   DeliveryOrder.DeliveryOrderId = @I_PKId
        GROUP BY DeliveryOrder.DeliveryOrderId, DeliveryOrder.MESDOName,DeliveryOrder.ContainerNumber, UpNumber, ProductRoot.ProductName,
                DeliveryOrderItem.CustomerOrder, CONVERT(CHAR, DeliveryOrderItem.ModifyDate, 23),
                DeliveryOrderItem.LGORT, DeliveryOrder.DeliveryOrderStatus, DeliveryOrder.DeliveryOrderName,
                DeliveryOrder.DeliveryStatus
        ORDER BY DeliveryOrder.DeliveryOrderName DESC; 

        RETURN 0;
    END;

	--向前台返回所有的数据时执行

	


    SELECT DISTINCT
            b.DeliveryOrderId, e.OrigDeliveryName, a.VBELN AS DeliveryNote, c.DeliveryQty, b.MESDOName,b.ContainerNumber, b.UpNumber,
            c.LGORT, CONVERT(CHAR, b.ModifyDate, 23) AS 交货日期, b.DeliveryOrderStatus, b.DeliveryOrderName, c.ProductId,
            b.AffirmUserId, b.DeleteFlag, b.CType, b.SAPMessage, c.CustomerOrder
    INTO    #temdelivery
    FROM    DeliveryRelease a WITH ( NOLOCK )
    INNER JOIN dbo.DeliveryOrder b WITH ( NOLOCK ) ON b.DeliveryReleaseId = a.DeliveryReleaseId
    INNER JOIN DeliveryOrderItem c WITH ( NOLOCK ) ON c.DeliveryOrderId = b.DeliveryOrderId
    LEFT JOIN dbo.OrigDelivery e WITH ( NOLOCK ) ON e.OrigDeliveryID = b.OrganID
    WHERE   a.CreateDate >= @CurrDate

    CREATE INDEX idx_idproductid ON #temdelivery(DeliveryOrderId,ProductId);

    SELECT DISTINCT
            DeliveryOrderId
    INTO    #temporderid
    FROM    #temdelivery;

    CREATE INDEX IDX_VENDIRID ON #temporderid(DeliveryOrderId);

    SELECT  b.DeliveryOrderId, b.ProductId, COUNT(b.WW_FGInventoryId) AS orderqty
    INTO    #wwfg
    FROM    #temporderid a
    INNER JOIN dbo.WW_FGInventory b ON b.DeliveryOrderId = a.DeliveryOrderId
    GROUP BY b.DeliveryOrderId, b.ProductId;

    CREATE INDEX idx_WWidproductid ON #wwfg(DeliveryOrderId,ProductId);

    SELECT  a.DeliveryOrderId, a.OrigDeliveryName AS '出货标示号', a.DeliveryNote AS DeliveryNote, a.MESDOName,a.ContainerNumber, a.UpNumber,
            ProductRoot.ProductName AS productname, a.DeliveryQty AS '预计出', b.orderqty AS '交货数量', a.交货日期,
            a.LGORT AS '仓位', CASE a.DeliveryOrderStatus
                               WHEN '10' THEN '未确认'
                               WHEN '20' THEN '已确认'
                               WHEN '30' THEN '同步成功'
                               WHEN '40' THEN '同步失败'
                             END MESStatus, a.DeliveryOrderName AS SAPDOName, SysUser.UserName, a.CustomerOrder,
            a.SAPMessage AS SAPStatus, CASE WHEN a.DeliveryOrderStatus = '30' THEN '[RowColor:YDZ]'
                                            WHEN a.DeliveryOrderStatus = '20' THEN '[RowColor:YAZ]'
                                            WHEN a.DeliveryOrderStatus = '40' THEN '[RowColor:Y4Z]'
                                            ELSE '[RowColor:Y0Z]'
                                       END ColorControlId
    FROM    #temdelivery a
    LEFT JOIN #wwfg b WITH ( NOLOCK ) ON b.DeliveryOrderId = a.DeliveryOrderId AND b.ProductId = a.ProductId
    LEFT JOIN ProductRoot WITH ( NOLOCK ) ON ( ProductRoot.DefaultProductId = a.ProductId )
    LEFT JOIN SysUser ON SysUser.UserId = a.AffirmUserId
    WHERE   a.CType = '2' AND ISNULL(a.DeleteFlag, '') <> 'X' 
    ORDER BY a.交货日期 DESC;

    DROP TABLE #temdelivery;
  
    DROP TABLE #temporderid;
    DROP TABLE #wwfg;


    RETURN 0;


END;





















