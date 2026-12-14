-- =============================================
-- Author:		<Larry>
-- Create date: <2020-06-19>
-- Description:	为StocktakePlanBase创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakePlanBaseTreeView]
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

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  StocktakeBaseId, CASE WHEN a.PdType = 1 THEN '复盘'
                                      WHEN a.PdType = 2 THEN '抽盘'
                                      ELSE '初盘'
                                 END AS StocktakeType, a.LotSN, a.Boxsn, b.ProductName, a.Qty AS BagQty, a.UpdateQty,
                a.ReQtyReason, a.DateCode AS 'D/C', c.VendorAbbr AS VendorName, d.CellName, Operator, StocktakeDate
        FROM    StocktakeBase a ( NOLOCK )
        INNER JOIN ProductRoot b ( NOLOCK ) ON a.ProductId = b.DefaultProductId
        LEFT JOIN Vendor c ( NOLOCK ) ON a.VendorId = c.VendorId
        LEFT JOIN Cell d ( NOLOCK ) ON a.CellId = d.CellId
        WHERE   StocktakeBaseId = @I_PKId AND a.IsCancel = 0
        ORDER BY StocktakeDate;
        RETURN 0;
    END;
			
	
	--向前台返回所有的数据时执行
    SELECT  StocktakeBaseId, CASE WHEN a.PdType = 1 THEN '复盘'
                                  WHEN a.PdType = 2 THEN '抽盘'
                                  ELSE '初盘'
                             END AS StocktakeType, a.LotSN, a.Boxsn, P.prdname AS ProductName, a.Qty AS BagQty, a.UpdateQty,
            a.ReQtyReason, a.DateCode AS 'D/C', ww.ProductionLotNO, c.VendorAbbr AS VendorName, d.CellName, a.Operator, f.SN AS '整板批号',
            StocktakeDate
    FROM    StocktakeBase a ( NOLOCK )
    INNER JOIN Product P ( NOLOCK ) ON P.ProductId = a.ProductId
    LEFT JOIN dbo.WW_RMInventory ww ( NOLOCK ) ON ww.LotSN = a.LotSN
    LEFT JOIN Vendor c ( NOLOCK ) ON a.VendorId = c.VendorId
    LEFT JOIN Cell d ( NOLOCK ) ON a.CellId = d.CellId
    LEFT JOIN StocktakeMergeItem e WITH (NOLOCK) ON a.LotSN = e.LotSN AND e.IsCancel = 0
    LEFT JOIN StocktakeMerge f WITH (NOLOCK) ON e.StocktakeMergeId = f.StocktakeMergeId AND f.IsCancel = 0
    WHERE   a.InventoryCheckId = @I_ParentPKId AND a.IsCancel = 0
    ORDER BY StocktakeDate DESC;
    RETURN 0;
END;


