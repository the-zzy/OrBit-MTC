
-- =============================================
-- Author:		<benson>
-- Create date: <06 22 2016  2:03PM>
-- Description:	为Model_CollectSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Model_CollectSettingMainView]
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
		Model_CollectSetting.Model_CollectSettingId,
		Model_CollectSetting.Sequence,
		Model_CollectSetting.SpecificationId,
		SpecificationRoot.SpecificationName,
		Model_CollectSetting.CollectItemId,		
		CollectItem.CollectItemName,
		Model_CollectSetting.IsEqual,
		Model_CollectSetting.IsSole,
		Model_CollectSetting.ModifyDate
	FROM    Model_CollectSetting
	inner join CollectItem on CollectItem.CollectItemId=Model_CollectSetting.CollectItemId
	inner join Specification on Specification.SpecificationId=Model_CollectSetting.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	where Model_CollectSettingId=@I_PKId

END