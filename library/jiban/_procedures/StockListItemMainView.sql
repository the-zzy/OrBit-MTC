
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <05 27 2020  9:54AM>
-- Description:	为StockListItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockListItemMainView]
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
		StockListItem.StockListItemId, 
		StockListItem.StockListId,
		--StockListItem.ItemSequence,
		--StockListItem.ItemStates,
		StockListItem.ProductId,
		ProductRoot.ProductName,
		Product.ProductDescription,
		StockListItem.QtyRequired,
		StockListItem.QtyIssued,
		StockListItem.HedgeQty,
		StockListItem.WorkcenterId as WareHouseId,
		Workcenter.WorkcenterName as WareHouseName,
		StockListItem.UOMId,
		UOM.UOMName
	FROM        StockListItem
	inner join Product on Product.ProductId=StockListItem.ProductId
	inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	left join Workcenter on Workcenter.WorkcenterId=StockListItem.WorkcenterId
	left join UOM on UOM.UOMId=StockListItem.UOMId
	where StockListItemId=@I_PKId

	return 0

END

