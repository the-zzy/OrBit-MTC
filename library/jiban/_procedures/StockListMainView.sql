-- =============================================
-- Author:		<HUALEI02>
-- Create date: <05 27 2020  9:54AM>
-- Description:	为StockList创建主视图
-- =============================================
CREATE PROCEDURE [dbo].[StockListMainView]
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
			StockListId,
                StockList.StockListName,
                StockList.StockListDescription,
				StockListType
			FROM        StockList
			where StockListId=@I_PKId
			return 0


END
	




