
-- =============================================
-- Author:		<benson>
-- Create date: <06 22 2016  2:49PM>
-- Description:	为Model_TestRule创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Model_TestRuleMainView]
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
		Model_TestRule.Model_TestRuleId,
		Model_TestRule.SpecificationId,
		SpecificationRoot.SpecificationName,
		Model_TestRule.TestItemId,
		UserCode.UserCodeName as TestItemName,
		Model_TestRule.TestRuleId,
		TestRule.TestRuleName,
		Model_TestRule.RTestRuleId,
		RTestRule.TestRuleName as RTestRuleName,
		Model_TestRule.ModifyDate
	FROM        Model_TestRule
	left join TestRule on TestRule.TestRuleId=Model_TestRule.TestRuleId
	left join TestRule as RTestRule on RTestRule.TestRuleId=Model_TestRule.RTestRuleId
	inner join Specification on Specification.SpecificationId=Model_TestRule.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	left join UserCode on UserCode.UserCodeId=Model_TestRule.TestItemId
	where Model_TestRuleId=@I_PKId
	return 0

END