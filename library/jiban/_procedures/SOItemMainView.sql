
-- =============================================
-- Author:		<benson>
-- Create date: <07 27 2016  3:45PM>
-- Description:	为SOItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SOItemMainView]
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
			SOItem.SOItemId,
			SOItem.LineSequence,
			[dbo].[RemoveZero](ProductRoot.ProductName) as ProductName,
			Product.ProductDescription,
			SOItem.SaleQty,
			SOItem.ModifyDate
		FROM        SOItem
		inner join Product on Product.ProductId=SOItem.ProductId
		inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where SOItem.SOItemId=@I_PKId
		order by LineSequence

		return 0

END