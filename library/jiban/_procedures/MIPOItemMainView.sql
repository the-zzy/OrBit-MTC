
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为PO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[MIPOItemMainView]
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
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  POItem.POItemId, POItem.POId, [dbo].[RemoveZero](POItem.ItemSequence) AS ItemSequence, POItem.ProductId,
            p.Vendor_ProductKey AS ProductName,  UOM.UOMName AS PurchaseUOM,
            CONVERT(FLOAT, POItem.ItemQtyRequired) AS ItemQtyRequired,
            --CONVERT(FLOAT, ( POItem.ItemQtyRequired - ISNULL(t2.StartedQty, 0) )) AS NStartedQty,
			CONVERT(FLOAT, ( POItem.ItemQtyRequired - POItem.ItemStartQty )) AS NStartedQty,
            CONVERT(FLOAT, ISNULL(POItem.ItemQtyReceived, 0)) AS ItemQtyReceived,
            CONVERT(FLOAT, ISNULL(t2.RejectedQty, 0)) AS ItemQtyRejected,RTRIM(po.VendorId) + '/'+ RTRIM(poitem.ProductId) AS Customerpn,
         POItem.POItemStatus,p.Vendor_ProductDesc ProductDescription
    FROM    POItem
	LEFT JOIN po WITH(NOLOCK) ON po.poid = poitem.poid 
    RIGHT JOIN Product ON Product.ProductId = POItem.ProductId
    RIGHT JOIN UOM ON UOM.UOMId = Product.PurchaseUOMId
    LEFT JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
    LEFT JOIN dbo.MIPOProduct p ON p.ProductId = Product.ProductId
    LEFT JOIN ( SELECT poitemid,SUM(a.ItemQtyDelivery - a.ItemQtyRejected) AS StartedQty,SUM(a.ItemQtyRejected) AS RejectedQty
                FROM    VendorDeliveryItem a
                WHERE   a.POItemId = @I_PKId AND ISNULL(A.DeleteFlag,'')<> '1'                GROUP BY a.POItemId
              ) AS t2 ON ( t2.POItemId = POItem.POItemId )
    WHERE   POItem.POItemId = @I_PKId
    ORDER BY POItem.ItemSequence;
			
    RETURN 0;

END;


