
-- =============================================
-- Author:		<Henry>
-- Create date: <10 18 2012 11:11AM>
-- Description:	为SPCTask创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SPCTaskViewMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT    dbo.SPCTask.SPCTaskId,dbo.SPCTask.SPCTaskName, dbo.SPCTask.SPCTaskDescription, dbo.SPCProject.SPCProjectName, dbo.SPCProject.SPCChartType, 
                      dbo.Customer.CustomerName + ' ' + dbo.Customer.CustomerDescription AS CustomerName, 
                      dbo.ProductRoot.ProductName + ' ' + dbo.Product.ProductRevision AS ProductName, dbo.Product.ProductDescription, dbo.Workcenter.WorkcenterName, 
                      dbo.SpecificationRoot.SpecificationName + ' ' + dbo.Specification.SpecificationRevision AS SpecificationName, dbo.SPCTask.ProductId, dbo.SPCTask.UOMId, 
                      dbo.SPCTask.WorkcenterId, dbo.SPCTask.SpecificationId, dbo.Equipment.FixedAssetNumber, dbo.SPCTask.EquipmentId, 
                      dbo.SPCTask.IsTimerRefresh,dbo.SPCTask.TimerInterval,dbo.SPCTask.IsUseSpecLimit, 
                      dbo.SPCTask.UpperSpecLimit, dbo.SPCTask.ControlTarget, dbo.SPCTask.LowerSpecLimit, dbo.UOM.UOMName, dbo.SPCTask.SPCGetDataName, 
                      dbo.SPCTask.SPCActionName, dbo.SysUser.UserName AS CreateUserName, dbo.SPCTask.CreateDate
			FROM         dbo.SPCProject INNER JOIN
                      dbo.SPCTask ON dbo.SPCProject.SPCProjectId = dbo.SPCTask.SPCProjectId LEFT OUTER JOIN
                      dbo.Customer ON dbo.SPCProject.CustomerId = dbo.Customer.CustomerId LEFT OUTER JOIN
                      dbo.Specification INNER JOIN
                      dbo.SpecificationRoot ON dbo.Specification.SpecificationRootId = dbo.SpecificationRoot.SpecificationRootId ON 
                      dbo.SPCTask.SpecificationId = dbo.Specification.SpecificationId LEFT OUTER JOIN
                      dbo.SysUser ON dbo.SPCTask.CreateUserId = dbo.SysUser.UserId LEFT OUTER JOIN
                      dbo.Equipment ON dbo.SPCTask.EquipmentId = dbo.Equipment.EquipmentId LEFT OUTER JOIN
                      dbo.Workcenter ON dbo.SPCTask.WorkcenterId = dbo.Workcenter.WorkcenterId LEFT OUTER JOIN
                      dbo.ProductRoot INNER JOIN
                      dbo.Product ON dbo.ProductRoot.ProductRootId = dbo.Product.ProductRootId ON dbo.SPCTask.ProductId = dbo.Product.ProductId LEFT OUTER JOIN
                      dbo.UOM ON dbo.SPCTask.UOMId = dbo.UOM.UOMId
			where SPCTaskId=@I_PKId
			return 0

END