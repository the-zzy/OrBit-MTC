
-- =============================================
-- Author:		<1001714>
-- Create date: <08 23 2021 10:24PM>
-- Description:	为ToDOListItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
-- =============================================
-- Author:		<1001714>
-- Create date: <08 23 2021 10:24PM>
-- Description:	为ToDOListItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToDOListItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView---WorkDate, AMPM, DevUser, KillTime, DataBaseName, PluginName, TableName, ProcName, WorkDesc, DailyWorkReview

    SELECT  a.ToDOListItemId, AssignDate, a.DevUser, p.PersonName AS DevUserName, TaskStep, TaskSequence, TaskDesc,
            a.CreateUserId, a.CreateDate,   WorkDate,AMPM ,KillTime ,DataBaseName ,PluginName ,TableName ,ProcName ,WorkDesc ,DailyWorkReview  
    FROM    ToDOListItem a LEFT JOIN (SELECT ToDOListItemId,MAX(CreateDate)AS CreateDate FROM dbo.ToDOListItemLot GROUP BY ToDOListItemId ) b ON b.ToDOListItemId = a.ToDOListItemId LEFT JOIN dbo.ToDOListItemLot c ON c.ToDOListItemId = b.ToDOListItemId AND c.CreateDate=b.CreateDate
    LEFT JOIN dbo.PersonInfo p WITH ( NOLOCK ) ON p.PersonNumber = a.DevUser
    WHERE   a.ToDOListItemId = @I_PKId;
    RETURN 0;

END;

