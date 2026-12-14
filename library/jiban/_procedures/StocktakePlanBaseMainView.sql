
-- =============================================
-- Author:		<Larry>
-- Create date: <2020-06-19>
-- Description:	为StocktakePlanBase创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakePlanBaseMainView]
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
			StocktakeBaseId,   
			case when a.PdType=1 then '复盘'
			when a.PdType=2 then '抽盘'
			else '初盘'end as StocktakeType,
            a.LotSN,
			a.BoxSN,
			b.ProductName,
			a.Qty as BagQty,
			a.UpdateQty,
			a.ReQtyReason,
			a.DateCode  as 'D/C',
			c.VendorAbbr as VendorName,
			d.CellName,
            Operator,
            StocktakeDate
		from  StocktakeBase a 
		inner join ProductRoot b on a.ProductId=b.DefaultProductId
		left join Vendor c on a.VendorId=c.VendorId
		left join Cell d on a.CellId=d.CellId
		where StocktakeBaseId=@I_PKId and a.IsCancel=0
		return 0

END
