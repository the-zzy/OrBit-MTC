
-- =============================================
-- Author:		<benson>
-- Create date: <08 12 2016  1:22PM>
-- Description:	为OrderStepLabel创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderStepLabelMainView]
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
		OrderStepLabel.OrderStepLabelId,
		OrderStepLabel.OrderFieldSettingId,
		--OrderStepLabel.Sequence,
		OrderStepLabel.SpecificationId,
		SpecificationRoot.SpecificationName,
		OrderStepLabel.LabelId,
		Label.LabelName,
		OrderStepLabel.OnLinePrintSqlStatementName,
		OrderStepLabel.StatementDescription,
		SysUser1.UserName as CreateUserName,
		SysUser2.UserName as ModifyUserName,
		OrderStepLabel.ModifyDate
	FROM        OrderStepLabel
	left join Specification on Specification.SpecificationId=OrderStepLabel.SpecificationId
	left join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	left join Label on Label.LabelId=OrderStepLabel.LabelId
	left join SysUser SysUser1 on SysUser1.UserId=OrderStepLabel.CreateUserId
	left join SysUser SysUser2 on SysUser2.UserId=OrderStepLabel.ModifyUserId
	where OrderStepLabelId=@I_PKId

	return 0

END