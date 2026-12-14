
-- =============================================
-- Author:		<benson>
-- Create date: <2016-04-22>
-- Description:	为IncomingOrderItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IncomingOrderItemLotMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	
	DECLARE @POItemId CHAR(12)= '';
    DECLARE @VendorDeliveryItemId CHAR(12)= '';

    DECLARE @MaxLotSN NVARCHAR(50)= '';
    DECLARE @MinLotSN NVARCHAR(50)= '';
    
    SELECT  @VendorDeliveryItemId = VendorDeliveryItemId, @POItemId = POItemId
    FROM    dbo.VendorDeliveryItemLot
    WHERE   VendorDeliveryItemLotId = @I_PKId; 

    IF ISNULL(@VendorDeliveryItemId, '') <> ''
    BEGIN
        SELECT  @MaxLotSN = MAX(LotSN), @MinLotSN = MIN(LotSN)
        FROM    dbo.VendorDeliveryItemLot WITH ( NOLOCK )
        WHERE   VendorDeliveryItemId = @VendorDeliveryItemId AND IsCancel = 0;  
    END;
    ELSE
    BEGIN
        SELECT  @MaxLotSN = MAX(LotSN), @MinLotSN = MIN(LotSN)
        FROM    dbo.VendorDeliveryItemLot WITH ( NOLOCK )
        WHERE   POItemId = @POItemId AND IsCancel = 0;  
    END;

    SELECT  dbo.VendorDeliveryItemLot.VendorDeliveryItemId, dbo.VendorDeliveryItemLot.LotSN AS MLotSN,
            dbo.VendorDeliveryItemLot.LotQty, dbo.VendorDeliveryItemLot.BoxSN,
            dbo.VendorDeliveryItemLot.ProductionDateCode, dbo.VendorDeliveryItemLot.ProductionLotNO,
            @MaxLotSN AS EndLotSN, @MinLotSN AS StartLotSN
    FROM    dbo.VendorDeliveryItemLot WITH ( NOLOCK )
    WHERE   VendorDeliveryItemLotId = @I_PKId;  
	
    RETURN 0;

END;

