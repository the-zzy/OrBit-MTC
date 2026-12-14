
-- =============================================
-- Author:		<andraw>
-- Create date: <04 21 2016 10:39AM>
-- Description:	为DeliveryOrderItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryOrderItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	DECLARE @startPalletsn VARCHAR(30)=''
	DECLARE @endPalletsn   VARCHAR(30)=''
	DECLARE @totalqty DECIMAL(18,4)=0
	DECLARE @NostartQty DECIMAL(18,4)=0
	DECLARE @startQty DECIMAL(18,4)=0
	DECLARE @parentid VARCHAR(12)=''
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	SELECT @startPalletsn = MIN(PalletSn),@endPalletsn = MAX(PalletSn),@parentid = MAX(Deliveryorderid) FROM dbo.DeliveryOrderItemlot 
	               WHERE DeliveryOrderItemid = @I_PKId
	 SELECT @totalqty = SUM(deliveryqty) FROM dbo.DeliveryOrderItem WHERE DeliveryOrderId = @parentid 
	 SELECT @StartQty =SUM(boxqty) FROM dbo.DeliveryOrderItemlot WHERE DeliveryOrderItemid = @I_PKId AND IsCancel = 0
	SELECT     
		DeliveryOrderItem.DeliveryOrderItemId,
        DeliveryOrderItem.DeliveryOrderId,
        DeliveryOrderItem.LineSequence,
        Product.Prdname as ProductName,
        DeliveryOrderItem.DeliveryQty,DeliveryOrderItem.DeliveryQty - ISNULL(@startQty,0) AS Nostartqty,
        LGORT,
        DeliveryOrderItem.CustomerOrder,
        DeliveryOrderItem.ModifyDate,
		DeliveryOrderItem.CreateDate,
	    @startPalletsn AS startPalletsn,@endPalletsn AS endPalletsn,@totalqty AS totalqty
	FROM        DeliveryOrderItem
	INNER JOIN Product ON DeliveryOrderItem.ProductId = Product.ProductId 
	where DeliveryOrderItem.DeliveryOrderItemId=@I_PKId and  DeliveryOrderItem.DeleteFlag<>'X'

	return 0

END