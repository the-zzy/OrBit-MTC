
-- =============================================
-- Author:		<bill>
-- Create date: <03 22 2012  5:48PM>
-- Description:	为PickingListItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BrazilMatPickingListItemLotMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT     PickingListItemLot.PickingListItemLotId, PickingListItemLot.PickingListItemId, PickingListItemLot.LotId, PickingListItemLot.LotSN, PickingListItemLot.Qty, 
		PickingListItemLot.StockOutName, SysUser.UserName AS StockOutUserName, PickingListItemLot.StockOutDatetime, PickingListItemLot.CreateDate
		FROM         PickingListItemLot LEFT OUTER JOIN
		SysUser ON PickingListItemLot.StockOutUserId = SysUser.UserId
		where PickingListItemLotId=@I_PKId
		return 0

END
