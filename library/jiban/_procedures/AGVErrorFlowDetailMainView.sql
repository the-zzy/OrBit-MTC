
-- =============================================
-- Author:		<YF1002>
-- Create date: <10 29 2022  1:46PM>
-- Description:	为AGVErrorFlow创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVErrorFlowDetailMainView]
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
                a.AGVTaskInstructItemId,b.TaskNo,
				  CASE a.IsSendAGV WHEN 0 THEN '未发送' 
		         WHEN 1 THEN '已发送'   WHEN 2 THEN '发送失败' END IsSendAGV,
		         CASE   WHEN  a.IsAGVMoveCell= 0 AND b.TaskState = 1 THEN '系统异常' 
			         WHEN  a.IsAGVMoveCell= 2  THEN '处理失败'   
					 ELSE CAST( a.IsAGVMoveCell AS CHAR)
			  END AS IsAGVMoveCell,a.Message

			FROM        dbo.AGVTaskInstructItem a 
			    INNER JOIN dbo.AGVTaskInstruct b ON b.AGVTaskInstructId = a.AGVTaskInstructId
			  
			where AGVTaskInstructItemid=@I_PKId
			return 0

END