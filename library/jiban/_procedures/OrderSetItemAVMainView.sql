
-- =============================================
-- Author:		<Andraw>
-- Create date: <2016.08.12>
-- Description:	删除OrderSetItem表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderSetItemAVMainView]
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
                OrderFieldSettingId,
                SNSTB,
                SNUnit,
                MacEth,
                CAID as CAID_,
                ChipId as ChipId_,
                MacBT,
                MacWifi2G4,
                MacWifi5G,
				EMMCID,
                MacNrc,
                MacCm,
                NuId as NuId_,
                SnSTBID,
                SnGD,
                SnPcba,
                SnFinger,
                SnPSU,
                SnHdmiCable,
                SnRemote,
                SnCard,
                Line as Line_,
                SnCarton,
                SnPallet,
                Option1,
                Option2,
                Option3,
                Option4,
                Option5,
                Option6,
                Option7,
                Option8,
                Option9,
                Option10,
				 PCBA_SN,
				 PCBA_MN,
				 BT_MAC,
			     Assm_SN,
				 Assm_MN,
				 ETH_MAC,
				 BT_RC_MAC,
				 XM_OP1,
				 XM_OP2,
                CreateUserId,
                IsPrint
			FROM        OrderSetItem
			where OrderSetItemId=@I_PKId
			return 0

END