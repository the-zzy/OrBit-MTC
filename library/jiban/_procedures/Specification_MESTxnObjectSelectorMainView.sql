
-- =============================================
-- Author:		<henry>
-- Create date: <01 29 2010  2:57PM>
-- Description:	为Specification_MESTxnObjectSelector创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Specification_MESTxnObjectSelectorMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT    dbo.Specification_MESTxnObjectSelector.MESTxnObjectParameterId, 
								  dbo.Specification_MESTxnObjectSelector.LinkCondition, 
								  '[' + dbo.MESTxnObjectParameter.DataType + ']' + dbo.MESTxnObject.MESTxnObjectName + '.' + dbo.MESTxnObjectParameter.TxnParameterName AS TxnParameterName,
								   dbo.Specification_MESTxnObjectSelector.CompareMethod, dbo.Specification_MESTxnObjectSelector.CompareValue
			FROM         dbo.Specification_MESTxnObjectSelector INNER JOIN
								  dbo.MESTxnObjectParameter ON 
								  dbo.Specification_MESTxnObjectSelector.MESTxnObjectParameterId = dbo.MESTxnObjectParameter.MESTxnObjectParameterId INNER JOIN
								  dbo.MESTxnObject ON dbo.MESTxnObjectParameter.MESTxnObjectId = dbo.MESTxnObject.MESTxnObjectId
			where Specification_MESTxnObjectSelectorId=@I_PKId
			return 0

END