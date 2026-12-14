
-- =============================================
-- Author:		<hualei01>
-- Create date: <06  8 2020 11:18AM>
-- Description:	为POPickList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[POPickListMainView]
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
				POPickListId,
				POItemId,
				a.ProductId,
				a.LineSequence,
				c.ProductName,
				b.ProductDescription,
				UOMName,
				a.ItemQtyRequired,
				a.ItemQtyIssued,
				a.BOMQtyRequired,
				a.CreateDate
			from  POPickList a
			inner join Product b on a.ProductId=b.ProductId
			inner join ProductRoot c on b.ProductRootId=c.ProductRootId
			inner join UOM on a.UOMId=UOM.UOMId
			where POPickListId=@I_PKId 
			return 0

END

