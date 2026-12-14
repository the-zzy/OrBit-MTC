
-- =============================================
-- Author:		<1001714>
-- Create date: <03  9 2021  7:33PM>
-- Description:	为SMT_SRTA_Schedule创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[SMT_SRTA_FGScheduleMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  SMT_SRTA_ScheduleId AS ScheduleNo, ScheduleName, ScheduleDate
    FROM    SMT_SRTA_Schedule
    WHERE   SMT_SRTA_ScheduleId = 'SRTA000000RT';
    RETURN 0;

END;