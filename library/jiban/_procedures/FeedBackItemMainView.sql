
-- =============================================
-- Author:		<1001714>
-- Create date: <06 27 2021  3:59PM>
-- Description:	为FeedBackItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FeedBackItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  FeedBackItemId, MOId, ERPIssuedQty, WARE_TYPE, RouteType, COMM_ITM, MAT_DESC1, MATERIAL2, MOQtyRequired, WO_CONSUM,
            VNDOC_NUM, BOMQty, FeedBackBatch, DIPProductName, QUANTITY2, SMTProductName, MATERIAL1, MI_PROJ1, MOName,
            MIDOC_ROW, EXT_QUAN, FeedBackId, MIDOC_NUM, QUANTITY1, MAT_DESC2, GOOD_BAD, VNDOC_ROW
    FROM    FeedBackItem
    WHERE   FeedBackItemId = @I_PKId;
    RETURN 0;

END;