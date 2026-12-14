
-- =============================================
-- Author:		<yf1002>
-- Create date: <06 15 2020  2:11PM>
-- Description:	为ToDOList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToDOListMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.TaskNum, a.TaskDate, a.TaskDeadDate, a.TaskName, a.TaskDesc, a.ApplyUser, p.PersonName AS ApplyUserName,
            a.ProjectMgr, ps.PersonName AS ProjectMgrName, a.TaskType, a.IsNextWeekToDo, a.IsFinished, a.TaskStatus,
            a.ScheduleFile
    FROM    ToDOList a
    LEFT JOIN dbo.PersonInfo p ( NOLOCK ) ON p.PersonNumber = a.ApplyUser
    LEFT JOIN dbo.PersonInfo ps ( NOLOCK ) ON ps.PersonNumber = a.ProjectMgr
    WHERE   ToDOListId = @I_PKId;
    RETURN 0;

END;







