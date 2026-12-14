
-- =============================================
-- Author:		<andraw>
-- Create date: <10 26 2016  9:04AM>
-- Description:	为Order_CollectSettingCheck创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Order_CollectSettingCheckMainView]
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
			Order_CollectSettingCheck.Order_CollectSettingCheckId,
			Order_CollectSettingCheck.CollectItemPrefix,
			Order_CollectSettingCheck.CollectItemLength,
			Order_CollectSettingCheck.ContainsChar,
			Order_CollectSettingCheck.StartValue,
			Order_CollectSettingCheck.AbortValue,
			Order_CollectSettingCheck.IsDigital,
			Order_CollectSettingCheck.StartBit,
			Order_CollectSettingCheck.AbortBit,
			Order_CollectSettingCheck.BitValue,
			Order_CollectSettingCheck.ModifyDate,
			Order_CollectSettingCheck.WarrantyBit,
			Order_CollectSettingCheck.IsCheckModel
		FROM        Order_CollectSettingCheck
		where Order_CollectSettingCheckId=@I_PKId
		return 0

END
