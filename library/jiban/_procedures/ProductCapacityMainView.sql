
-- =============================================
-- Author:		<phoenix>
-- Create date: <10 27 2016  4:46PM>
-- Description:	为ProductCapacity创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductCapacityMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			
    SELECT  a.ProductId, c.ProductName AS ProductName, b.ProductDescription, a.Capacity, a.MachineCapacity, Rhythm,
            a.MachineWorkQty, a.ManualWorkQty, a.WorkPersonQty, d.UserName, '' AS ModifyOperator,a.Remarks, a.MakeType,
            a.InterceptionStaffing, a.PortableStaffing, a.Overtime, a.OverwritingReasons,
			a.MachineFrontQty,a.HandFrontQty,a.BehindQty,a.TestQty,
			'-' AS AlarmLine0,
			a.IsAutoCalculateCapacity, CAST(a.ComponentCycleTime AS VARCHAR(10)) AS ComponentCycleTime,
			a.PanelOperators,a.FixtureOperators, a.PressOperators, a.InsertOperators,
			a.DifficultInsertComponents,a.BOMComponents, a.ExcludedPartNumber
    FROM    ProductCapacity a
    INNER JOIN Product b ON a.ProductId = b.ProductId
    INNER JOIN ProductRoot c ON a.ProductId = c.DefaultProductId
    LEFT JOIN SysUser d ON a.CreateUserId = d.UserId
    WHERE   ProductCapacityId = @I_PKId;
    RETURN 0;

END;





