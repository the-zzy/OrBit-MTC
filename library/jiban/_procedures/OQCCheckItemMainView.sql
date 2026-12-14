
-- =============================================
-- Author:		<Andraw>
-- Create date: <05 16 2016 12:22PM>
-- Description:	为OQCCheckItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQCCheckItemMainView]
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
                OQCCheckItem.OQCCheckItemId,
                OQCCheckItem.LotSN,
				ShipPallet.PalletSN,
                OQCCheckItem.DefectCodeName,
                OQCCheckItem.DefectDescription,
				OQCCheckItem.Operator as CheckUserName,
                OQCCheckItem.CheckDate
			FROM        OQCCheckItem
			left join ShipBox on ShipBox.LotId=OQCCheckItem.LotId and ShipBox.IsCancel=0
			left join ShipPallet on ShipPallet.BoxSN=ShipBox.BoxSN and ShipPallet.IsCancel=0
		
			where OQCCheckItemId=@I_PKId
			return 0

END
