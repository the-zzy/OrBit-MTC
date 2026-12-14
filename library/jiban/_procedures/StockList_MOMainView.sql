
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <05 27 2020  9:54AM>
-- Description:	为StockList_MO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockList_MOMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	 SELECT     
		StockList_MO.StockList_MOId,
		StockList_MO.MOId,
		MO.MOName,
		replace(StockList_MO.BoardFace,'面','') as BoardFace,
		ProductRoot.ProductName,
		MO.MOQtyRequired,
		NowRequiredQty,
		Product.ProductDescription,
		Workcenter.WorkCenterId,
		WorkcenterDescription  AS ProductWorkcenterName,
		Sequence as CTypeSequence,
		ATypeSequence
		
	FROM        StockList_MO
	inner join MO on MO.MOId=StockList_MO.MOId
	inner join Product on Product.ProductId=MO.ProductId
	inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	LEFT join dbo.Workcenter on dbo.StockList_MO.WorkcenterID = Workcenter.WorkcenterID
	where StockList_MOId=@I_PKId
		
	return 0
END
