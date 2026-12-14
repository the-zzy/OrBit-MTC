
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SRMVendorDeliveryItemLotMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--RETURN 
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	DECLARE @startlotsn NVARCHAR(50)=''
	DECLARE @EndLotsn   NVARCHAR(50)=''
	DECLARE @vendordeliveryitemid VARCHAR(12)=''
	SELECT @vendordeliveryitemid = VendorDeliveryItemId FROM dbo.VendorDeliveryItemLot WITH(NOLOCK) WHERE VendorDeliveryItemLotId = @I_PKId
	SELECT @startlotsn = MIN(lotsn),@EndLotsn = MAX(lotsn) FROM dbo.VendorDeliveryItemLot WHERE VendorDeliveryItemId = @vendordeliveryitemid

			
	SELECT     
		VendorDeliveryItemLot.VendorDeliveryItemId, 
		VendorDeliveryItemLot.BoxSN,
		VendorDeliveryItemLot.LotSN as MLotSN, 
		Convert(float,VendorDeliveryItemLot.LotQty) as LotQty,
		VendorDeliveryItemLot.ProductionDateCode, 
        VendorDeliveryItemLot.ProductionLotNO,
		VendorDeliveryItemLot.IsReceiveScan,@startlotsn AS StartLotsn,@EndLotsn AS EndLotsn	
	FROM         dbo.VendorDeliveryItemLot WITH(NOLOCK)
    where     VendorDeliveryItemLotId=@I_PKId  
	
	return 0

END

