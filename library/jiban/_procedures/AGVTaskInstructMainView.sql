
-- =============================================
-- Author:		<yf1002>
-- Create date: <11  2 2022  3:56PM>
-- Description:	为AGVTaskInstruct创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVTaskInstructMainView]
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
                CarNo,
                TaskNo,
                ReceivingPort,
               CASE TaskType WHEN   0 THEN '上储' WHEN 1 THEN '下储' END TaskType,
                CarFull ,CreateDate,
                 CASE TaskState WHEN   0 THEN '运行中' WHEN 1 THEN '已结束' END TaskState
         
			FROM        AGVTaskInstruct
			where AGVTaskInstructId=@I_PKId
			return 0

END
