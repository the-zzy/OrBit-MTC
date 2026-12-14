
-- =============================================
-- Author:		<benson>
-- Create date: <03 24 2015  2:05PM>
-- Description:	为Product_TestRule创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Product_TestRuleMainView]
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
		Product_TestRule.Product_TestRuleId,
		Product_TestRule.SpecificationId,
		SpecificationRoot.SpecificationName,
		Product_TestRule.TestItemId,
		UserCode.UserCodeName as TestItemName,
		Product_TestRule.TestRuleId,
		TestRule.TestRuleName,
		Product_TestRule.RTestRuleId,
		RTestRule.TestRuleName as RTestRuleName,
		Product_TestRule.ModifyDate
	FROM        Product_TestRule
	left join TestRule on TestRule.TestRuleId=Product_TestRule.TestRuleId
	left join TestRule as RTestRule on RTestRule.TestRuleId=Product_TestRule.RTestRuleId
	inner join Specification on Specification.SpecificationId=Product_TestRule.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	left join UserCode on UserCode.UserCodeId=Product_TestRule.TestItemId
	where Product_TestRuleId=@I_PKId

	return 0

END