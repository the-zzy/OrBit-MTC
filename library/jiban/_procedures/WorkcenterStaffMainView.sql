
-- =============================================
-- Author:		<1001714>
-- Create date: <05 10 2023  3:34PM>
-- Description:	为WorkcenterStaff创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WorkcenterStaffMainView]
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
				--WorkcenterStaffId,
                WorktimeGroup,
                CreateUserId,
                CASE WHEN OperatorType = 0 THEN '标准岗位'
	        		WHEN OperatorType = 1 THEN '不良超标预警'
                	WHEN OperatorType = 2 THEN '首件确认审批'
                	WHEN OperatorType = 3 THEN '品质巡检'
                	ELSE '未知' END AS OperatorTypeInfo,
                GWName,
                WorkcenterId,
                EmpNo,
                OperatorType,
                WorktimeGroupSwitch
			FROM        WorkcenterStaff
			where WorkcenterStaffId=@I_PKId
			return 0

END