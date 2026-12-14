
-- =============================================
-- Author:		<1001714>
-- Create date: <08  8 2020 10:49AM>
-- Description:	为MIDeliveryOrderItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[MIDeliveryOrderItemMainView]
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
                IS_IDENTIFICATION,
                ZZSKU,
                ZZPO_NO,
                BATCH_ID,
                BRAND,
                XMSTO_ITEM_NO,
                ZZREQLN,
                ZZASN,
                ZZPRODUCT_ID,
                EXT_DOC_ITEM,
                ZZQUANTITY,
                BATCH_ROW,
                ZZPO_ITEM_ID,
                CREATED_AT,
                PLACE,
                XMSTO_NO,
                ZZREQNR,
                APP_MODELS,
                MIDeliveryOrderId,
                ZZITEM_ID,
                ZZOPEN_QTY,
                ADDRESS_DETAIL,
                ZZUNIT,
                CHANGED_AT,
                BRAND_TYPE,
                DeliveryStatus,
                ZZVPRODUCT_ID,
                EXT_DOC_NO
			FROM        MIDeliveryOrderItem
			where MIDeliveryOrderItemId=@I_PKId
			return 0

END