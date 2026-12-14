
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为创建主视图
-- =============================================
CREATE  PROCEDURE [dbo].[MIPODeliveryTreeView]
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

    DECLARE @DivisionId VARCHAR(20)= '';
    DECLARE @VendorId VARCHAR(20)= '';
    DECLARE @VendorDeliveryName VARCHAR(30)= '';


    IF @I_PKId <> ''
    BEGIN
        SELECT  a.VendorDeliveryItemId, b.VendorDeliveryName, CASE WHEN ISNULL(qc.IsCost, 0) = 1 THEN '已上传小米'
                                                                   ELSE '未上传小米'
                                                              END AS '是否上传小米',
                CAST(a.LineSequence AS NVARCHAR(100)) AS LineSequence, q.POName, c.ItemSequence,
                d.prdname AS productname, e.Vendor_ProductKey, a.ItemQtyDelivery, a.ItemQtyReceived, a.ItemQtyRejected,
                d.ProductDescription, a.ItemQtyDelivery - ISNULL(ta.deliveryqty, 0) AS NStartedQty
        FROM    VendorDeliveryItem a WITH(NOLOCK)
        INNER JOIN dbo.VendorDelivery b WITH(NOLOCK) ON b.VendorDeliveryId = a.VendorDeliveryId
        LEFT JOIN POItem c WITH(NOLOCK) ON c.POItemId = a.POItemId
        LEFT JOIN PO q WITH(NOLOCK) ON q.POId = c.POId
        LEFT  JOIN Product d WITH(NOLOCK) ON d.ProductId = a.ProductId
        LEFT JOIN dbo.MIPOProduct e WITH(NOLOCK) ON a.ProductId = e.ProductId
        LEFT JOIN dbo.IQCCheckinLot qc WITH(NOLOCK) ON qc.Vendordeliveryitemid = a.VendorDeliveryItemId
        LEFT JOIN (
                    SELECT  VendorDeliveryItemId, SUM(LotQty) AS deliveryqty
                    FROM    dbo.VendorDeliveryItemLot WITH(NOLOCK)
                    WHERE   POId = @I_PKId AND ISNULL(IsCancel, 0) <> 1
                    GROUP BY VendorDeliveryItemId
                  ) AS ta ON ta.VendorDeliveryItemId = a.VendorDeliveryItemId
        WHERE   a.POId = @I_PKId AND ISNULL(a.DeleteFlag, '') NOT IN ( '1', 'X' );
		

        RETURN 0;
    END;


    IF @I_ParentPKId <> ''
    BEGIN
			
        SELECT  a.VendorDeliveryItemId, b.VendorDeliveryName,  CASE WHEN ISNULL(qc.IsCost, 0) = 1 THEN '已上传小米'
                                                                   ELSE '未上传小米'
                                                              END AS '是否上传小米', CAST(a.LineSequence AS NVARCHAR(100)) AS LineSequence,
                q.POName, c.ItemSequence, d.prdname AS productname, e.Vendor_ProductKey, a.ItemQtyDelivery,
                a.ItemQtyReceived, a.ItemQtyRejected, a.ItemQtyDelivery - ISNULL(ta.deliveryqty, 0) AS NStartedQty,
                d.ProductDescription
        FROM    VendorDeliveryItem a WITH(NOLOCK)
        INNER JOIN dbo.VendorDelivery b WITH(NOLOCK) ON b.VendorDeliveryId = a.VendorDeliveryId
        LEFT JOIN POItem c WITH(NOLOCK) ON c.POItemId = a.POItemId
        LEFT JOIN PO q WITH(NOLOCK) ON q.POId = c.POId
        LEFT JOIN Product d WITH(NOLOCK) ON d.ProductId = a.ProductId
        LEFT JOIN dbo.MIPOProduct e WITH(NOLOCK) ON a.ProductId = e.ProductId
		 LEFT JOIN dbo.IQCCheckinLot qc WITH(NOLOCK) ON qc.Vendordeliveryitemid = a.VendorDeliveryItemId
        LEFT JOIN (
                    SELECT  VendorDeliveryItemId, SUM(LotQty) AS deliveryqty
                    FROM    dbo.VendorDeliveryItemLot WITH(NOLOCK)
                    WHERE   POId = @I_ParentPKId AND ISNULL(IsCancel, 0) <> 1
                    GROUP BY VendorDeliveryItemId
                  ) AS ta ON ta.VendorDeliveryItemId = a.VendorDeliveryItemId
        WHERE   a.POId = @I_ParentPKId AND ISNULL(a.DeleteFlag, '') NOT IN ( '1', 'X' );

        RETURN 0;
    END;

    SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
            VendorDelivery.VendorDeliveryDescription, VendorDelivery.ModifyDate
    FROM    VendorDelivery WITH(NOLOCK)
    WHERE   VendorDeliveryType = 'M101'
    ORDER BY VendorDelivery.VendorDeliveryName DESC;

    RETURN 0;
		
END;














