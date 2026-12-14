
-- =============================================
-- Author:		<1001714>
-- Create date: <08  8 2020 10:49AM>
-- Description:	为MIDeliveryOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[MIDeliveryOrderMainView]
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
                SyncStatus,
                VENDOR_NAME,
                DeliveryStatus,
                ZZTRANS_MODEL,
                ZZDRIVER_NAME,
                LIFNR_DG,
                ZZASN_TYPE,
                ZZARRIVE_TIME1,
                ZZSEAL_NO,
                RESERVE_TIME,
                ZZRECEIVE_ADDR,
                ZZCARRIER_NO,
                ZZSHIP_PHON,
                ZZDRIVER_PHON,
                ZZDRIVER_LICENSE,
                SyncDate,
                ZZSHIP_DATE,
                IMCLR,
                ZZARRIVE_TIME,
                ZZCANCELED,
                BUKRS,
                ZZSHIP_ADDR,
                ZZCARRIER,
                SHORT_NAME,
                ZZSHIP_NAME,
                ASN_DESC,
                ZZASN,
                ZZLICENSE_NUMB,
                RESERVE_DATE,
                LIFNR,
                ZZWAREHOUSE_ID,
                ROAD_TRANSPORT_NO,
                SHIP_EMAIL
			FROM        MIDeliveryOrder
			where MIDeliveryOrderId=@I_PKId
			return 0

END