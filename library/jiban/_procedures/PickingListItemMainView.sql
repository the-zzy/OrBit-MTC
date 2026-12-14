
-- =============================================
-- Author:		<Gavin>
-- Create date: <03  2 2012  3:21PM>
-- Description:	为PickingListItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PickingListItemMainView]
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
		PickingListItem.PickingListId, 
		PickingListItem.ProductId, 
		ProductRoot.ProductName + ' ' + Product.ProductRevision AS ProductName, 
		Product.ProductDescription, 
		PickingListItem.QtyRequired, 
		LotTable.QtyIssued, 
		MO.MOName,PickingListItem.LGORT,
		Factory.FactoryName,
		Workcenter.WorkcenterName,
		UOM.UOMName AS PickingListUOMName, 
		PickingListItem.CreateDate,
		PickingListItem.ModifyDate,PickingListItem.QtyIssued AS Lotqty
	FROM  PickingListItem 
	INNER JOIN Product ON Product.ProductId = PickingListItem.ProductId 
	INNER JOIN ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	LEFT JOIN UOM ON UOM.UOMId = PickingListItem.PickingListUOMId 
	LEFT JOIN MO on MO.MOId=PickingListItem.MOId
	LEFT JOIN Factory on Factory.FactoryId=PickingListItem.FactoryId
	LEFT JOIN Workcenter on Workcenter.WorkcenterId=PickingListItem.WorkcenterId
	left outer join (select PickingListItemId,isnull(SUM(Qty),0) as QtyIssued from PickingListItemLot 
		where PickingListItemLot.PickingListItemId=@I_PKId 
		group by PickingListItemId) as LotTable on PickingListItem.PickingListItemId = LotTable.PickingListItemId
	where PickingListItem.PickingListItemId=@I_PKId
	
	return 0

END

