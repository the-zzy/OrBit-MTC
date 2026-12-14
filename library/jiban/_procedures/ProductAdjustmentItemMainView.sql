
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  4 2020  1:45PM>
-- Description:	为ProductAdjustmentItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductAdjustmentItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		
		 select
			PA.ProductAdjustmentItemId,
			PA.ProductAdjustmentId,
			PA.LineSequence,
			PR.ProductName as BeProductName,
			PD.ProductDescription as BeProductDescription,
			UOM1.UOMName as BeUOMName,
			WK.WorkcenterName as BeWareHouseName,
			PA.TransferQty,
			PA.IssueTransferQty,
			PA.IssuePutWayQty,
			PR1.ProductName as AFProductName,
			PD1.ProductDescription as AFProductDescription,
			UOM2.UOMName as AFUOMName,
			WK1.WorkcenterName as AFWareHouseName,
			PA.CreateDate 
		from ProductAdjustmentItem PA
		inner join Product PD on PA.BeProductId=PD.ProductId
		inner join ProductRoot PR on PD.ProductId=PR.DefaultProductId
		left join UOM UOM1 ON PA.BeUOMId=UOM1.UOMId
		inner join Product PD1 on PA.AFProductId=PD1.ProductId
		inner join ProductRoot PR1 on PD1.ProductId=PR1.DefaultProductId
		left join UOM UOM2 ON PA.AFUOMId=UOM2.UOMId
		left join Workcenter WK on PA.BEWareHouseId=WK.WorkcenterId
		left join Workcenter WK1 on PA.AFWareHouseId=WK1.WorkcenterId
		where PA.ProductAdjustmentItemId=@I_PKId
		return 0

END

