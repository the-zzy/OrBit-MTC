
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-05>
-- Description:	为MiscDeliveryItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MiscDeliveryItemTreeView]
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
        SELECT  a.VendorDeliveryItemId, a.LineSequence, CASE 
			   -- WHEN a.DeleteFlag = '1'   THEN '已删除'
                                                             WHEN a.VendorDeliveryItemStatus = '00' THEN '新建'
                                                             WHEN a.VendorDeliveryItemStatus = '05' THEN '待检'
                                                             WHEN a.VendorDeliveryItemStatus = '10' THEN '待检'
                                                             WHEN a.VendorDeliveryItemStatus = '15' THEN '送货不足'
                                                             WHEN a.VendorDeliveryItemStatus = '20' THEN '入库失败'
                                                             WHEN a.VendorDeliveryItemStatus = '30' THEN '已检验'
                                                             WHEN a.VendorDeliveryItemStatus = '35' THEN '未提交'
                                                             WHEN a.VendorDeliveryItemStatus = '45' THEN '部分验退'
                                                             WHEN a.VendorDeliveryItemStatus = '50' THEN '入库完成'
                                                             WHEN a.VendorDeliveryItemStatus = '70' THEN '已换单入库'
                                                             WHEN a.VendorDeliveryItemStatus = '90' THEN '已删除'
                                                             WHEN a.VendorDeliveryItemStatus = '40' THEN '退货'
                                                        END AS VendorDeliveryItemStatus, c.VendorName, c.VendorAbbr,
                a.POItemId, b.prdname AS ProductName, f.Vendor_ProductKey, CONVERT(DECIMAL(18, 2), a.ItemQtyDelivery) AS ItemQtyDelivery,
                e.Deliveryordername AS '点收单号', IIF(ISNULL(d.IsQMS, 0) = 1, '已报检', '未报检') AS 'IQC报检', a.Lgort,
                ISNULL(a.ItemQtyDelivery - ISNULL(a.StartLotqty, 0), 0) AS NStartedQty, a.ItemQtyReceived,
                a.ItemQtyRejected, b.ProductDescription
        FROM    VendorDeliveryItem a
        INNER JOIN Product b ON b.ProductId = a.ProductId
        LEFT JOIN dbo.Vendor c ON c.VendorId = a.VendorId
        LEFT JOIN dbo.Vendordeliveryresitem d ON d.Vendordeliveryresitemid = a.VendordeliveryResitemid
        LEFT JOIN dbo.VendorDeliveryRes e ON e.VendorDeliveryResID = a.vendordeliveryresid
		LEFT JOIN Vendor_Product f ON a.VendorId = f.VendorId AND a.ProductId = f.ProductId
        WHERE   VendorDeliveryId = @I_ParentPKId AND a.DeleteFlag <> 'X';

        RETURN 0;

    END;

    IF @I_PKId <> ''
    BEGIN

        SELECT  a.VendorDeliveryItemId, a.POItemId, b.prdname AS ProductName, a.Lgort,
                CONVERT(DECIMAL(18, 2), a.ItemQtyDelivery) AS ItemQtyDelivery,
                ISNULL(a.ItemQtyDelivery - ISNULL(a.StartLotqty, 0), 0) AS NStartedQty, a.ItemQtyReceived,
                a.ItemQtyRejected, b.ProductDescription
        FROM    VendorDeliveryItem a
        INNER JOIN Product b ON b.ProductId = a.ProductId
        WHERE   a.VendorDeliveryItemId = @I_PKId;

        RETURN 0;
    END;

    SELECT  a.VendorDeliveryItemId, c.VendorName, c.VendorAbbr, a.POItemId, b.prdname AS ProductName, a.Lgort,
            CONVERT(DECIMAL(18, 2), a.ItemQtyDelivery) AS ItemQtyDelivery,
            ISNULL(a.ItemQtyDelivery - ISNULL(a.StartLotqty, 0), 0) AS NStartedQty, a.ItemQtyReceived, a.ItemQtyRejected,
            b.ProductDescription
    FROM    VendorDeliveryItem a
    INNER JOIN Product b ON b.ProductId = a.ProductId
    LEFT JOIN dbo.Vendor c ON c.VendorId = a.VendorId
    WHERE   a.CreateDate >= GETDATE() - 360;

    RETURN 0;
END;



