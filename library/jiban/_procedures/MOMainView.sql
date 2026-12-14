
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

SELECT     dbo.MO.MOName, dbo.Product.ProductDescription, dbo.MO.CreateDate, dbo.MO.MOTypeId, dbo.UserCode.UserCodeName AS MOType, dbo.MO.MOStatus, 
                      dbo.MO.ProductId, dbo.ProductRoot.ProductName, dbo.MO.PlannedDateFrom, dbo.MO.PlannedDateTo, dbo.MO.MOQtyRequired, dbo.MO.ExecuteDateFrom, 
                      dbo.MO.ExecuteDateTo, dbo.MO.MOQtyDone, dbo.Workflow.WorkflowId, dbo.WorkflowRoot.WorkflowName + ' ' + dbo.Workflow.WorkflowRevision AS WorkflowName, 
                      dbo.MO.MODescription
FROM         dbo.WorkflowRoot INNER JOIN
                      dbo.Workflow ON dbo.WorkflowRoot.WorkflowRootId = dbo.Workflow.WorkflowRootId RIGHT OUTER JOIN
                      dbo.UserCode RIGHT OUTER JOIN
                      dbo.MO ON dbo.UserCode.UserCodeId = dbo.MO.MOTypeId LEFT OUTER JOIN
                      dbo.ProductRoot INNER JOIN
                      dbo.Product ON dbo.ProductRoot.ProductRootId = dbo.Product.ProductRootId ON dbo.MO.ProductId = dbo.Product.ProductId ON 
                      dbo.Workflow.WorkflowId = dbo.MO.WorkflowId
where MOId=@I_PKId
return 0

END