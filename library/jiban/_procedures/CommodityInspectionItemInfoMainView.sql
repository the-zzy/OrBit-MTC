
-- =============================================
-- Author:		<ldm>
-- Create date: <12 26 2017 10:16AM>
-- Description:	为CommodityInspectionItemInfo创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[CommodityInspectionItemInfoMainView]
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
                OrderSetItemId,
                N_Assm_MN,
                BT_MAC,
                Assm_MN,
                CodeContent,
                N_CodeContent,
                SN,
                Assm_SN,
                IsCancel,
                N_SN,
                N_Assm_SN,
                N_BT_MAC,
                N_ETH_MAC,
                ETH_MAC
			FROM        CommodityInspectionItemInfo
			where CommodityInspectionItemInfoId=@I_PKId
			return 0

END