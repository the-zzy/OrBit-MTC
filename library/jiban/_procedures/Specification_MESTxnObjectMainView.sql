


-- =============================================
-- Author:		<administrator>
-- Create date: <07  5 2009  5:34PM>
-- Description:	为Specification_MESTxnObject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Specification_MESTxnObjectMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.Specification_MESTxnObject.MESTxnObjectId, dbo.Specification_MESTxnObject.IsMoveInTxn,dbo.MESTxnObject.MESTxnObjectName, 
								  dbo.MESTxnObject.MESTxnObjectType + ' ' + dbo.SysParameter.ParameterDescription AS MESTxnObjectType, 
								  dbo.MESTxnObject.MESTxnObjectDesc,dbo.Specification_MESTxnObject.MESTxnObjecSelectCondition
			FROM         dbo.SysParameter INNER JOIN
								  dbo.MESTxnObject ON dbo.SysParameter.ParameterValue = dbo.MESTxnObject.MESTxnObjectType RIGHT OUTER JOIN
								  dbo.Specification_MESTxnObject ON dbo.MESTxnObject.MESTxnObjectId = dbo.Specification_MESTxnObject.MESTxnObjectId
			where Specification_MESTxnObjectId=@I_PKId and dbo.SysParameter.ParameterName='[MES Events]'
			return 0

END

