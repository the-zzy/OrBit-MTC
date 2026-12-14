
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为创建主视图
-- =============================================
CREATE PROCEDURE [dbo].[MIPOItemLotMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
    DECLARE @maxlotsn NVARCHAR(50)= '';
    DECLARE @minlotsn NVARCHAR(50)= '';
    DECLARE @poitemid NVARCHAR(12)= '';
    DECLARE @vendordeliveryitemid VARCHAR(12)= '';



    SELECT  @vendordeliveryitemid = VendorDeliveryItemId, @poitemid = POItemId
    FROM    dbo.VendorDeliveryItemLot WITH ( NOLOCK )
    WHERE   VendorDeliveryItemLotId = @I_PKId
	AND ISNULL(@I_PKId,'') <> '';  

    IF ISNULL(@vendordeliveryitemid, '') <> ''
    BEGIN
        SELECT  @maxlotsn = MAX(LotSN), @minlotsn = MIN(LotSN)
        FROM    dbo.VendorDeliveryItemLot WITH ( NOLOCK )
        WHERE   VendorDeliveryItemId = @vendordeliveryitemid AND IsCancel = 0
		AND ISNULL(@vendordeliveryitemid,'') <> '';
    END;
    ELSE
    BEGIN
        SELECT  @maxlotsn = MAX(LotSN), @minlotsn = MIN(LotSN)
        FROM    dbo.VendorDeliveryItemLot WITH ( NOLOCK )
        WHERE   POItemId = @poitemid AND IsCancel = 0
		AND ISNULL(@POItemId,'') <> '';  
    END;

    SELECT  a.VendorDeliveryItemId, a.LotSN AS MLotSN, a.BoxSN, a.LotQty, b.OrigalVendorAbbr AS Brand,
            b.MaterialDescription AS VendorPN, a.ProductionDateCode, a.ProductionLotNO, a.IsReceiveScan,
            @maxlotsn AS EndLotsn, @minlotsn AS StartLotSN
    FROM    dbo.VendorDeliveryItemLot a WITH ( NOLOCK )
    LEFT JOIN dbo.OrigalVendorMaterial b WITH ( NOLOCK ) ON b.OrigalVendorMaterialID = a.OrigalVendorMaterialId
    WHERE   VendorDeliveryItemLotId = @I_PKId
	AND ISNULL(@I_PKId,'') <> '';
	
    RETURN 0;

END;




