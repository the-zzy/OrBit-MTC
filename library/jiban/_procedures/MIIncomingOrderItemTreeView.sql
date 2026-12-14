
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	
-- =============================================
CREATE PROCEDURE [dbo].[MIIncomingOrderItemTreeView]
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

	
    IF @I_ParentPKId <> ''
    BEGIN 
        SELECT  VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.LineSequence,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, p.Vendor_ProductKey AS ProductName, PO.POName,
                POItem.ItemSequence, CASE VendorDeliveryItemStatus
                                       WHEN '00' THEN '新建'
                                       WHEN '10' THEN '启动批号'
                                       WHEN '15' THEN '已点收'
                                       WHEN '20' THEN '错误'
                                       WHEN '30' THEN '已点收'
                                       WHEN '40' THEN '入库失败'
                                       WHEN '50' THEN '已完成'
                                     END AS 状态,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyDelivery) AS ItemQtyDelivery,
                CONVERT(DECIMAL(18, 2), ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(VendorDeliveryItem.startlotqty, 0), 0)) AS NStartedQty,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyReceived) AS ItemQtyReceived,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyRejected) AS ItemQtyRejected,
                p.Vendor_ProductDesc ProductDescription
        FROM    VendorDeliveryItem WITH(NOLOCK)
        LEFT  JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId
        LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId
        LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId
        LEFT JOIN Vendor ON Vendor.VendorId = VendorDeliveryItem.VendorId
        LEFT JOIN dbo.MIPOProduct p ON p.ProductId = Product.ProductId
        WHERE   VendorDeliveryItem.VendorDeliveryId = @I_ParentPKId AND ISNULL(VendorDeliveryItem.DeleteFlag, '') IN (
                '', '0' );
        RETURN 0;

    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.LineSequence,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
                [dbo].[RemoveZero](p.Vendor_ProductKey) AS ProductName, p.Vendor_ProductDesc AS ProductDescription,
                CASE VendorDeliveryItemStatus
                  WHEN '00' THEN '新建'
                  WHEN '10' THEN '启动批号'
                  WHEN '15' THEN '已点收'
                  WHEN '20' THEN '错误'
                  WHEN '30' THEN '已点收'
                  WHEN '40' THEN '入库失败'
                  WHEN '50' THEN '已完成'
                END AS 状态, CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyDelivery) AS ItemQtyDelivery,
                CONVERT(DECIMAL(18, 2), ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(VendorDeliveryItem.startlotqty, 0), 0)) AS NStartedQty,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyReceived) AS ItemQtyReceived,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyRejected) AS ItemQtyRejected
        FROM    VendorDeliveryItem
        LEFT  JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId
        LEFT JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
        LEFT JOIN Vendor ON Vendor.VendorId = VendorDeliveryItem.VendorId
        LEFT JOIN dbo.MIPOProduct p ON p.ProductId = Product.ProductId
       
        WHERE   VendorDeliveryItem.VendorDeliveryItemId = @I_PKId AND ISNULL(VendorDeliveryItem.DeleteFlag, '') IN ( '',
                                                                                                        '0' );

        RETURN 0;
    END;

    SELECT  VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.LineSequence,
            Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, p.Vendor_ProductKey AS ProductName,
            p.Vendor_ProductDesc AS ProductDescription, CASE VendorDeliveryItemStatus
                                                          WHEN '00' THEN '新建'
                                                          WHEN '10' THEN '启动批号'
                                                          WHEN '15' THEN '已点收'
                                                          WHEN '20' THEN '错误'
                                                          WHEN '30' THEN '已点收'
                                                          WHEN '40' THEN '入库失败'
                                                          WHEN '50' THEN '已完成'
                                                        END AS 状态,
            CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyDelivery) AS ItemQtyDelivery,
            CONVERT(DECIMAL(18, 2), ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(VendorDeliveryItem.startlotqty, 0), 0)) AS NStartedQty,
            CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyReceived) AS ItemQtyReceived,
            CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyRejected) AS ItemQtyRejected
    FROM    VendorDeliveryItem
    LEFT JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId
    LEFT JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
    LEFT JOIN Vendor ON Vendor.VendorId = VendorDeliveryItem.VendorId
    LEFT JOIN dbo.MIPOProduct p ON p.ProductId = Product.ProductId
  
    WHERE   ISNULL(VendorDeliveryItem.DeleteFlag, '') IN ( '', '0' );

    RETURN 0;
END;



