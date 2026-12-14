-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  6 2020  5:01PM>
-- Description:	为LXProductBackItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LXProductBackItemMainView]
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
				LX.ProductId,
                PR.ProductName,
				PD.ProductDescription,
				LX.BackWareHouseId,
				WK.WorkcenterName as BackWareHouse,
				LX.UOMId,			
				U.UOMName,
                LX.BackQty,
				LX.StartUpQty,
                LX.RetiredQty
			FROM        LXProductBackItem LX
			inner join Product PD on LX.ProductId=PD.ProductId
			inner join ProductRoot PR on PD.ProductId=PR.DefaultProductId
			inner join UOM U on LX.UOMId=U.UOMId
			inner join Workcenter WK on WK.WorkcenterId=LX.BackWareHouseId
			where LXProductBackItemId=@I_PKId
			return 0

END

