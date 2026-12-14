
-- =============================================
-- Author:		<andraw>
-- Create date: <10 26 2016  9:04AM>
-- Description:	为Order_CollectSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Order_CollectSettingMainView]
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
		Order_CollectSetting.Order_CollectSettingId,
		OrderFieldSettingId,
			Order_CollectSetting.Sequence,
		Order_CollectSetting.SpecificationId,
		SpecificationRoot.SpecificationName,	
	
		Order_CollectSetting.CollectItemId,		
		CollectItem.CollectItemName,
		Order_CollectSetting.CollectGroup,
		Order_CollectSetting.PairField,
		Order_CollectSetting.IsSole,
		Order_CollectSetting.IsEqual,
		Order_CollectSetting.IsEqualStep,
		Order_CollectSetting.CreateDate,
		Order_CollectSetting.ModifyDate
	FROM        Order_CollectSetting
	left join CollectItem on CollectItem.CollectItemId=Order_CollectSetting.CollectItemId
	left join Specification on Specification.SpecificationId=Order_CollectSetting.SpecificationId
	left join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
			where Order_CollectSettingId=@I_PKId
			return 0

END