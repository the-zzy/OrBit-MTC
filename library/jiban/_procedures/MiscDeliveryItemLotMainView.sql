
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-05>
-- Description:	为MiscDeliveryItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MiscDeliveryItemLotMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	DECLARE @maxlotsn VARCHAR(80)=''
	DECLARE @minLotsn VARCHAR(80)=''
	DECLARE @Vendordelieryitemid VARCHAR(12)=''
	SELECT TOP 1 @Vendordelieryitemid =VendorDeliveryitemid FROM dbo.VendorDeliveryItemLot WITH(NOLOCK) WHERE VendorDeliveryItemLotId = @I_PKId

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
			
	SELECT @maxlotsn = MAX(LotSN),@minLotsn = MIN(lotsn) FROM dbo.VendorDeliveryitemlot WITH(NOLOCK) WHERE VendorDeliveryItemId = @Vendordelieryitemid
	SELECT     
		dbo.VendorDeliveryItemLot.VendorDeliveryItemId, 
		dbo.VendorDeliveryItemLot.LotSN, 
		dbo.VendorDeliveryItemLot.BoxSN,
		dbo.VendorDeliveryItemLot.LotQty,
		dbo.VendorDeliveryItemLot.ProductionDateCode,
		dbo.VendorDeliveryItemLot.ProductionLotNO,@maxlotsn AS Endlotsn,@minLotsn AS StartLotsn
	FROM         dbo.VendorDeliveryItemLot 
    where     VendorDeliveryItemLotId=@I_PKId  
	
	return 0

END

--SELECT * FROM dbo.VendorDeliveryitemlot WHERE lotsn ='RK00000000106463'