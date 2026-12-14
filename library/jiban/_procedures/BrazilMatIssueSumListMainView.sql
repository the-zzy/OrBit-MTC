
-- =============================================
-- Author:		<1001714>
-- Create date: <01  6 2020  8:07PM>
-- Description:	为BrazilMatIssueList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE     PROCEDURE [dbo].[BrazilMatIssueSumListMainView]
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

    DECLARE @CustomerId VARCHAR(50)= '';


    SELECT  @CustomerId = CustomerId
    FROM    BrazilMatIssue
    WHERE   BrazilMatIssueId = @I_ParentPKId;

	--SELECT @I_PKId AS productid,@I_Parameter AS ProductName
	--RETURN 0


    IF @I_PKId <> ''
    BEGIN
	   ---SELECT @productid = productid FROM 
        SELECT  p.productid, p.prdname AS ProductName, SUM(m.ItemQtyRequired) '需求数', c.PackingQty AS '最小包装', c.SafeStockQty AS '安全库存',
                0 AS '实扣', 0 AS '最小'
        FROM    dbo.MO b ( NOLOCK )
		INNER JOIN dbo.BrazilMatIssueItem q ON q.MOId = b.moid
        LEFT JOIN dbo.MOItem m ( NOLOCK ) ON m.MOId = b.MOId
        LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = m.ProductId AND c.CustomerId = @CustomerId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = m.ProductId
        WHERE   p.ProductId = @I_PKId
        GROUP BY p.productid,p.prdname, c.PackingQty, c.SafeStockQty;

        RETURN 0;

    END;   

    SELECT  p.productid, p.prdname AS ProductName, SUM(m.ItemQtyRequired) '需求数', c.PackingQty AS '最小包装', c.SafeStockQty AS '安全库存',
            0 AS '实扣', 0 AS '最小'
    FROM    dbo.MO b ( NOLOCK )
    LEFT JOIN dbo.MOItem m ( NOLOCK ) ON m.MOId = b.MOId
    LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = m.ProductId AND c.CustomerId = @CustomerId
    LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = m.ProductId
    WHERE   p.prdname = @I_PKId
    GROUP BY p.productid,p.prdname, c.PackingQty, c.SafeStockQty;

    RETURN 0;
END;




--SELECT * FROM dbo.VendorDelivery WHERE VendorDeliveryName ='N120022000121'
--UPDATE  dbo.VendorDeliveryItem  WHERE VendorDeliveryId ='VDD10000IO1Z'  

--SELECT * FROM dbo.VendorDeliveryItemLot WHERE BoxSN ='BDZW010000009933'
--SELECT SUM(lotqty)  FROM dbo.VendorDeliveryItemLot WHERE poitemid ='POI100019QUU'   AND IsReceiveScan =1
--SELECT * FROM poitem WHERE poitemid ='POI100019QUU'

--SELECT * FROM dbo.DataChainTEST WHERE lotsn ='515TG3101M01/1010373000-00142'



