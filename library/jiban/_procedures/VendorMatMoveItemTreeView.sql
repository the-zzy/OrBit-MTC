
-- =============================================
-- Author:		<1001942>
-- Create date: <07  2 2021  8:35PM>
-- Description:	为VendorMatMoveItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorMatMoveItemTreeView]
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
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    VendorMatMoveItem
        WHERE   VendorMatMoveItemId = @I_PKId; 
        RETURN 0;
    END;

    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  a.VendorMatMoveItemId, a.VendorMatMoveId, a.LineSequence, d.prdname, a.LGORT, c.POName,
                mp.Vendor_ProductKey, a.CustomerProductName, a.ItemQty, a.ScannedQty
        FROM    VendorMatMoveItem a
        LEFT JOIN dbo.POItem b ON b.POItemId = a.POItemId
        LEFT JOIN dbo.PO c ON c.POId = b.POId
        LEFT JOIN dbo.Product d ON a.ProductId = d.ProductId
        LEFT JOIN dbo.MIPOProduct mp ON mp.ProductId = a.ProductId
        WHERE   VendorMatMoveId = @I_ParentPKId; 
        RETURN 0;
    END;

    SELECT  *
    FROM    VendorMatMoveItem;
    RETURN 0;
END;

