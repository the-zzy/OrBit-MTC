
-- =============================================
-- Author:		<benson>
-- Create date: <03 24 2015 12:06PM>
-- Description:	为Product_CollectSettingCheck创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Product_CollectSettingCheckMainView]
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
		Product_CollectSettingCheck.Product_CollectSettingCheckId,
		Product_CollectSettingCheck.CollectItemPrefix,
		Product_CollectSettingCheck.CollectItemLength,
		Product_CollectSettingCheck.ContainsChar,
		Product_CollectSettingCheck.StartValue,
		Product_CollectSettingCheck.AbortValue,
		Product_CollectSettingCheck.StartBit,
		Product_CollectSettingCheck.AbortBit,
		Product_CollectSettingCheck.BitValue,
		Product_CollectSettingCheck.ModifyDate,
		Product_CollectSettingCheck.warrantybit,
		Product_CollectSettingCheck.IsCheckModel
	FROM        Product_CollectSettingCheck
	where Product_CollectSettingCheckId=@I_PKId
	return 0

END
