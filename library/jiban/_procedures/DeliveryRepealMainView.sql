
-- =============================================
-- Author:		<phoenix>
-- Create date: <12 24 2016  4:08PM>
-- Description:	为DeliveryRepeal创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryRepealMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @DeliveryOrderId char(12)
	declare @ProductId char(12)

	set @DeliveryorderId=''
	set @ProductId=''

	select 
		@DeliveryOrderId=DeliveryOrderId,
		@ProductId=ProductId 
	from DeliveryOrderItem 
	where DeliveryOrderItemId=@I_PKId

		SELECT    a.DeliveryRepealId,a.DeliveryOrderId,a.ProductId,c.ProductName,b.ProductDescription,a.LotSn,a.operator,d.PersonName,a.Createdate as '创建时间'
		FROM        DeliveryRepeal a 
		left join product b on a.productid=b.ProductId	
		left join productRoot c on c.DefaultProductId=b.ProductId
		left join PersonInfo d on a.operator=d.PersonNumber		
		where a.DeliveryOrderId=@DeliveryorderId and a.productid=@ProductId and a.DeliveryRepealId=@I_PKId

		return 0

END