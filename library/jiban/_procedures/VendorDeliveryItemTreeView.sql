
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryItemTreeView]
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
    DECLARE @ststus VARCHAR(10)= '';
    DECLARE @vendordeliveryid VARCHAR(12)= '';
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	
    PRINT @I_ParentPKId;
    IF @I_ParentPKId <> ''
    BEGIN
        UPDATE  a
        SET     a.VendorDeliveryItemStatus = CASE b.IsSAP
                                               WHEN 1 THEN '50'
                                               WHEN 2 THEN '20'
                                               WHEN 5 THEN '35'
                                               ELSE a.VendorDeliveryItemStatus
                                             END
        FROM    dbo.VendorDeliveryItem a
        INNER JOIN dbo.IQCCheckinLot b ON b.Vendordeliveryitemid = a.VendorDeliveryItemId
        WHERE   b.Vendordeliveryid = @I_ParentPKId AND b.CheckQty > 0;

        UPDATE  VendorDeliveryItem
        SET     VendorDeliveryItemStatus = CASE VendorDeliveryItemStatus
                                             WHEN '0' THEN '00'
                                             WHEN '5' THEN '05'
                                             WHEN '8' THEN '10'
                                             ELSE ISNULL(VendorDeliveryItemStatus, '00')
                                           END
        WHERE   VendorDeliveryId = @I_ParentPKId;	  
			

        SELECT  @ststus = MIN(VendorDeliveryItemStatus), @vendordeliveryid = VendorDeliveryId
        FROM    dbo.VendorDeliveryItem
        WHERE   vendordeliveryresid = @I_ParentPKId
        GROUP BY VendorDeliveryId; 
        UPDATE  VendorDelivery
        SET     VendorDeliveryStatus = @ststus
        WHERE   VendorDeliveryId = @vendordeliveryid;

       
        SELECT  VendorDeliveryItem.VendorDeliveryItemId, 
			--VendorDeliveryItem.LineSequence,
                Product.prdname AS ProductName, Product.ProductDescription, PO.POName, UOM.UOMName AS PurchaseUOM,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyDelivery) AS ItemQtyDelivery,
                ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(T2.StartedQty, 0), 0) AS NStartedQty,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyReceived) AS ItemQtyReceived,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyRejected) AS ItemQtyRejected, RequiredDeliveryDate,
                T1.IQCResult, SysUser.UserName AS IQCUserName, IQCDate
        FROM    VendorDeliveryItem
        LEFT JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId
        LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId
        LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId
        LEFT JOIN UOM ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId
        LEFT JOIN SysUser ON SysUser.UserId = VendorDeliveryItem.IQCUserId
        LEFT JOIN (
                    SELECT  ParameterValue, ParameterDescription AS IQCResult
                    FROM    dbo.SysParameter
                    WHERE   ( ParameterName = '[IQC Result]' )
                  ) AS T1 ON dbo.VendorDeliveryItem.IQCResult = T1.ParameterValue
        LEFT JOIN (
                      SELECT    SUM(ISNULL(LotQty, 0)) AS StartedQty, a.VendorDeliveryItemId
                      FROM      VendorDeliveryItemLot a
					  INNER JOIN dbo.VendorDeliveryItem b ON b.VendorDeliveryItemId = a.VendorDeliveryItemId
                      WHERE    b.VendorDeliveryItemId = @I_ParentPKId AND ISNULL(a.IsCancel, 0) = 0
                      GROUP BY  a.VendorDeliveryItemId
                  ) AS T2 ON VendorDeliveryItem.VendorDeliveryItemId = T2.VendorDeliveryItemId
        WHERE   VendorDeliveryItem.VendorDeliveryId = @I_ParentPKId
        ORDER BY VendorDeliveryItem.LineSequence;

        RETURN 0;

    END;

    IF @I_PKId <> ''
    BEGIN

        SELECT  VendorDeliveryItem.VendorDeliveryItemId, 
			--VendorDeliveryItem.LineSequence,
                Product.prdname AS ProductName, Product.ProductDescription, PO.POName, UOM.UOMName AS PurchaseUOM,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyDelivery) AS ItemQtyDelivery,
                ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(T2.StartedQty, 0), 0) AS NStartedQty,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyReceived) AS ItemQtyReceived,
                CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyRejected) AS ItemQtyRejected, RequiredDeliveryDate,
                T1.IQCResult, SysUser.UserName AS IQCUserName, IQCDate
        FROM    VendorDeliveryItem
        LEFT JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId
        LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId
        LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId
        LEFT JOIN UOM ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId
        LEFT JOIN SysUser ON SysUser.UserId = VendorDeliveryItem.IQCUserId
        LEFT JOIN (
                    SELECT  ParameterValue, ParameterDescription AS IQCResult
                    FROM    dbo.SysParameter
                    WHERE   ( ParameterName = '[IQC Result]' )
                  ) AS T1 ON dbo.VendorDeliveryItem.IQCResult = T1.ParameterValue
        LEFT OUTER JOIN (
                          SELECT    SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
                          FROM      VendorDeliveryItemLot
                          WHERE     ISNULL(VendorDeliveryItemLot.IsCancel, 0) = 0
                          GROUP BY  VendorDeliveryItemId
                        ) AS T2 ON VendorDeliveryItem.VendorDeliveryItemId = T2.VendorDeliveryItemId
        WHERE   VendorDeliveryItem.VendorDeliveryItemId = @I_PKId
        ORDER BY VendorDeliveryItem.LineSequence;

        RETURN 0;
    END;

    SELECT  VendorDeliveryItem.VendorDeliveryItemId, 
		--VendorDeliveryItem.LineSequence,
            [dbo].[RemoveZero](ProductRoot.ProductName) AS ProductName, Product.ProductDescription, PO.POName,
            UOM.UOMName AS PurchaseUOM, CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyDelivery) AS ItemQtyDelivery,
            ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(T2.StartedQty, 0), 0) AS NStartedQty,
            CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyReceived) AS ItemQtyReceived,
            CONVERT(DECIMAL(18, 2), VendorDeliveryItem.ItemQtyRejected) AS ItemQtyRejected, RequiredDeliveryDate,
            T1.IQCResult, SysUser.UserName AS IQCUserName, IQCDate
    FROM    VendorDeliveryItem
    LEFT JOIN ProductRoot
    LEFT JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId ON VendorDeliveryItem.ProductId = Product.ProductId
    LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId
    LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId
    LEFT JOIN UOM ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId
    LEFT JOIN SysUser ON SysUser.UserId = VendorDeliveryItem.IQCUserId
    LEFT JOIN (
                SELECT  ParameterValue, ParameterDescription AS IQCResult
                FROM    dbo.SysParameter
                WHERE   ( ParameterName = '[IQC Result]' )
              ) AS T1 ON dbo.VendorDeliveryItem.IQCResult = T1.ParameterValue
    LEFT OUTER JOIN (
                      SELECT    SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
                      FROM      VendorDeliveryItemLot
                      WHERE     ISNULL(VendorDeliveryItemLot.IsCancel, 0) = 0
                      GROUP BY  VendorDeliveryItemId
                    ) AS T2 ON VendorDeliveryItem.VendorDeliveryItemId = T2.VendorDeliveryItemId
    ORDER BY VendorDeliveryItem.LineSequence;

    RETURN 0;
END;

