
-- =============================================
-- Author:		<1001714>
-- Create date: <08 24 2021  9:58AM>
-- Description:	为XMStockMoveDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[XMStockMoveDetailMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  XMStockMoveMasterId, batch_id, batch_row, midoc_num, midoc_row, vndoc_num, vndoc_row, material1, mat_desc1,
            quantity1, mi_proj1, material2, mat_desc2, quantity2, mi_proj2, ware_type, good_bad, wo_consum, comm_itm,
            remark1, remark2, Remarks, FromTable, FromTableId, CreateDate, ModifyDate, IsCancel
    FROM    XMStockMoveDetail
    WHERE   XMStockMoveDetailId = @I_PKId;
    RETURN 0;

END;
