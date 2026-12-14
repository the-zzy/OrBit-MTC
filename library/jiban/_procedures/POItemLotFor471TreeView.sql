
-- =============================================
-- Author:		<1001942>
-- Create date: <07  2 2021  8:35PM>
-- Description:	为VendorMatMoveItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[POItemLotFor471TreeView]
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
   
    DECLARE @VendorMatMoveItemId CHAR(12);

	SELECT @VendorMatMoveItemId = d.VendorMatMoveItemId
	FROM PO a
	INNER JOIN POItem b ON a.POId = b.POId
	INNER JOIN VendorMatMove c ON a.POName = c.MatMoveName
	INNER JOIN VendorMatMoveItem d ON d.VendorMatMoveId = c.VendorMatMoveId AND d.POItemId = b.POItemId
	WHERE b.POItemId = @I_ParentPKId;

    
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  a.VendorMatMoveItemLotId, b.prdname, a.BoxSN, a.LotSN, a.LotQty, a.Operator, a.CreateDate
        FROM    VendorMatMoveItemLot a
        LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
        WHERE   VendorMatMoveItemId = @VendorMatMoveItemId
        ORDER BY a.CreateDate ASC 
        
        RETURN 0;
    END;
END;

