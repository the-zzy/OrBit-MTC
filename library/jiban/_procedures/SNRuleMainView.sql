
-- =============================================
-- Author:		<benson>
-- Create date: <03 21 2016  3:57PM>
-- Description:	为SNRule创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SNRuleMainView]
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
		SNRule.SNRuleId,  
		SNRule.SNRuleName,
		SNRule.IsActivity,
		SNRule.SNRuleDescription,
		SNRule.SNLength,
		SNRule.CustomerId,
		Customer.CustomerName,
		SNRule.SNRuleTypeId,
		UserCode1.UserCodeName as SNRuleType,	
		SNRule.StartCounter,
		SNRule.IsProductCounter,
		UserCode2.UserCodeName+' '+UserCode2.UserCodeDescription as CounterRule,
		CounterLength,
		HexaDecimal,
		SNRule.CreateUserId,
		SysUser1.UserName as CreateUserName,
		SNRule.CreateDate,
		SNRule.ModifyUserId,
		SysUser2.UserName as ModifyUserName,
		SNRule.ModifyDate
	FROM SNRule
	left join Customer on Customer.CustomerId=SNRule.CustomerId
	left join SysUser SysUser1 on SysUser1.UserId=SNRule.CreateUserId
	left join SysUser SysUser2 on SysUser2.UserId=SNRule.ModifyUserId
	left join UserCode UserCode1 on UserCode1.UserCodeId=SNRule.SNRuleTypeId and UserCode1.ParentUserCodeId='URC1000000NR'
	left join UserCode UserCode2 on UserCode2.UserCodeName=SNRule.CounterRule and UserCode2.ParentUserCodeId='URC1000000NU'
	where SNRuleId=@I_PKId
	return 0

END