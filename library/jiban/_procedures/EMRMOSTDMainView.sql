
-- =============================================
-- Author:		<Billy>
-- Create date: <2018.03.29>
-- Description:	为EMR MO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EMRMOSTDMainView]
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
		MO.MOId,
		[dbo].[RemoveZero](MO.MOName) as MOName, 
		MO.MOTypeId, 
		UserCodeDescription AS MOType, 
		MOStatusTable.BillStatesDescription as MOStatus, 
		MO.MOERPStatus,
		MO.MODescription, 
		MO.ProductId, 
		ProductRoot.ProductName as ProductName, 		
		CONVERT(float,MO.MOQtyRequired) as MOQtyRequired, 
		(select COUNT(MOItemLotId) as StartQty from MOItemLot where MOItemLot.MOId=MO.MOId) as MOQtyStart,
		CONVERT(float,MO.MOQtyDone) as MOQtyDone, 
		Product.ProductDescription,
		MO.PlannedDateFrom, 
		MO.PlannedDateTo,		
		MO.ExecuteDateFrom, 
		MO.ExecuteDateTo,
		MO.WorkflowId,
		WorkflowRoot.WorkflowName,
		Factory.FactoryName,
		MO.SOName,
		MO.ModifyDate
	FROM  MO       
	LEFT OUTER JOIN (SELECT BillStates.BillStates,BillStates.BillStatesDescription
		FROM        Bill LEFT OUTER JOIN
		BillStates ON Bill.BillId =BillStates.BillId
	WHERE     (Bill.BillName = N'MO')) as MOStatusTable on MO.MOStatus=MOStatusTable.BillStates
	LEFT OUTER JOIN SysUser ON MO.ApproveUserId = SysUser.UserId 
	LEFT OUTER JOIN SysUser AS SysUser_1 ON MO.CreateUserId = SysUser_1.UserId 
	LEFT OUTER JOIN UserCode ON MO.MOTypeId = UserCode.UserCodeId 
	LEFT OUTER JOIN Product ON MO.ProductId = Product.ProductId 
	LEFT OUTER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
	LEFT OUTER JOIN Workflow on Workflow.WorkflowId=MO.WorkflowId
	LEFT OUTER JOIN WorkflowRoot on WorkflowRoot.WorkflowRootId=Workflow.WorkflowRootId
	LEFT OUTER JOIN Factory on Factory.FactoryId=MO.FactoryId
	where MO.MOId=@I_PKId
	
	return 0

END