
-- =============================================
-- Author:		<1001942>
-- Create date: <05  5 2020  4:47PM>
-- Description:	为TVBonusPositionPerson创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVBonusPositionPersonMainView] 
@I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  TVBonusPositionPersonId, TVBonusPositionId, a.WorkTimeGroup, c.WorkcenterName, a.WorkcenterId, a.PersonInfoId, b.PersonNumber
    FROM    TVBonusPositionPerson a
	LEFT JOIN dbo.PersonInfo b ON a.PersonInfoId = b.PersonInfoId
	LEFT JOIN dbo.Workcenter c ON a.WorkcenterId = c.WorkcenterId
    WHERE   TVBonusPositionPersonId = @I_PKId;
    RETURN 0;

END;







