
-- =============================================
-- Author:		<1001942>
-- Create date: <05  6 2020  8:10PM>
-- Description:	为TVBonusRhythm创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVBonusRhythmMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  TVBonusRhythmId, TVBonusPositionId, a.WorkcenterId, b.WorkcenterName, 
	ModelSize, ModelRhythm,a.NWorkcenterId,c.WorkcenterName AS NWorkcenterName,
	a.ToolBoardSize,a.SuitRhythm,a.UnSuitRhythm,a.ModifyDescription, CreateUserId
    FROM    TVBonusRhythm a
	LEFT JOIN dbo.Workcenter b ON b.WorkcenterId = a.WorkcenterId
	LEFT JOIN dbo.Workcenter c ON a.NWorkcenterId = c.WorkcenterId
    WHERE   TVBonusRhythmId = @I_PKId;
    RETURN 0;

END;





