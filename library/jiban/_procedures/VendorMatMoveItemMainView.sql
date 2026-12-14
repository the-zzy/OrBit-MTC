
-- =============================================
-- Author:		<1001942>
-- Create date: <07  2 2021  8:35PM>
-- Description:	为VendorMatMoveItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorMatMoveItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.VendorMatMoveItemId, VendorMatMoveId, a.LineSequence, c.POName, d.prdname, ItemQty, ScannedQty,
            a.ProductId, a.POItemId
    FROM    VendorMatMoveItem a
    LEFT JOIN dbo.POItem b ON b.POItemId = a.POItemId
    LEFT JOIN dbo.PO c ON c.POId = b.POId
    LEFT JOIN dbo.Product d ON d.ProductId = a.ProductId
    WHERE   VendorMatMoveItemId = @I_PKId;
    RETURN 0;

END;


