
-- =============================================
-- Author:		<1001714>
-- Create date: <08 24 2021  9:57AM>
-- Description:	为XMStockMoveApplyDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[XMStockMoveApplyDetailMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  XMStockMoveApplyMasterId, midoc_num, midoc_row, material1, quantity1, meins1, bsart, ebeln, ebelp, material2,
            quantity2, meins2, bednr, Remarks, CreateDate, ModifyDate, LastChange, ProductId1, ProductId2, POId,
            POItemId
    FROM    XMStockMoveApplyDetail
    WHERE   XMStockMoveApplyDetailId = @I_PKId;
    RETURN 0;

END;
