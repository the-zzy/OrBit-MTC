
-- =============================================
-- Author:		<1001570>
-- Create date: <04 25 2020 10:01AM>
-- Description:	为BonusQCMinus创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BonusQCMinusMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  WorkCenterName, CASE WHEN WorkingTime = 'dipd' THEN 'DIP白班'
                                 WHEN WorkingTime = 'dipn' THEN 'DIP夜班'
                                 WHEN WorkingTime = 'dip' THEN 'DIP长白班'
                                 WHEN WorkingTime = 'SMTD' THEN 'SMT白班'
                                 WHEN WorkingTime = 'SMTN' THEN 'SMT夜班'
                            END AS WorkingTime, PositionName, MinusMoney, MinusReason, MinusDate
    FROM    BonusQCMinus
    WHERE   BonusQCMinusId = @I_PKId;
    RETURN 0;

END;