
-- =============================================
-- Author:		<yf1002>
-- Create date: <09 22 2022  3:05PM>
-- Description:	为StockIssuedOrderItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[StockIssuedOrderItemMainView]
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
                ReMainQty,
                WorkCenterid,
                CreateDte,
                StockIssuedorderId,
                MoRequestQty,
                Moid,
                IssuedQty
			FROM        StockIssuedOrderItem
			where StockIssuedOrderItemId=@I_PKId
			return 0

END