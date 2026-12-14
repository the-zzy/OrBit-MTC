
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 29 2018  3:54PM>
-- Description:	为DeliveryOrderItemlot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryOrderItemlotLCDMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	DECLARE @DeliveryOrderItemID VARCHAR(12)=''
     DECLARE @startpalletsn VARCHAR(50)=''
	 DECLARE @endpalletsn   VARCHAR(50)=''
	 DECLARE @startlotsn VARCHAR(50)=''
	 DECLARE @endlotsn   VARCHAR(50)=''
	 SELECT @DeliveryOrderItemID = DeliveryOrderItemid FROM dbo.DeliveryOrderItemlot WHERE DeliveryOrderItemlotid = @I_PKId
	 SELECT  @startpalletsn= min(palletsn), @endpalletsn= MAX(palletsn),
	         @startlotsn = MIN(lotsn),@endlotsn = MAX(lotsn)
	  from         DeliveryOrderItemlot
			where DeliveryOrderItemID=@DeliveryOrderItemID


			SELECT     
			   DeliveryOrderItemlotid,
                DelvieryOrderItemlotStatus,
                BoxQty,
                IsCancel,
                Productid,
                BoxSn,
                IsIssued,
                Deliveryorderid,
                IsReceived,
                ReceivedDate,
                PalletSn,
                Createuserid,
                Lotsn,@startlotsn AS startlotsn,@endlotsn AS endlotsn,
				      @startpalletsn AS startpalletsn,@endpalletsn AS endpalletsn,
                IsIssuedDate
			FROM        DeliveryOrderItemlot
			where DeliveryOrderItemlotId=@I_PKId
			return 0

END