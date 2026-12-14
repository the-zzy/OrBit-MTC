


-- =============================================
-- Author:		<henry>
-- Create date: <08 31 2009  7:00PM>
-- Description:	为Feeder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FeederMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			
	SELECT     dbo.Feeder.FeederName, dbo.Feeder.FeederDescription, dbo.Feeder.IsActivity,dbo.Feeder.BuyDate, dbo.Feeder.TotalUsedCount, dbo.Feeder.UsedCount, 
						  dbo.Feeder.RepairCount, dbo.Feeder.RepairDate, dbo.Lot.LotSN, dbo.SysUser.UserName
	FROM         dbo.Feeder LEFT OUTER JOIN
						  dbo.SysUser ON dbo.Feeder.UserId = dbo.SysUser.UserId LEFT OUTER JOIN
						  dbo.Lot ON dbo.Feeder.LotId = dbo.Lot.LotId
	where FeederId=@I_PKId
	return 0



END

