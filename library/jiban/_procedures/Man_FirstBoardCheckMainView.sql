
-- =============================================
-- Author:		<HJKJ001>
-- Create date: <09 24 2023  4:29PM>
-- Description:	为Man_FirstBoardCheck创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Man_FirstBoardCheckMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  Man_FirstBoardCheckId, PCIPAddress, Man_FirstBoardCheck.FBCCode, Man_FirstBoardCheck.PLCode,
            Man_FirstBoardCheck.ProductCode, Man_FirstBoardCheck.ProductName, Man_FirstBoardCheck.BoardSide,
            Man_FirstBoardCheck.WoCode, Man_FirstBoardCheck.LotNumber, Man_FirstBoardCheck.BoardQty,
            Man_FirstBoardCheck.CheckResult, Man_FirstBoardCheck.Status, Man_FirstBoardCheck.Remarks,
            Man_FirstBoardCheck.Creator, Man_FirstBoardCheck.CreationDate, Man_FirstBoardCheck.Modifier,
            Man_FirstBoardCheck.ModificationDate, Man_FirstBoardCheck.TotalQty, Man_FirstBoardCheck.AutomationQty,
            Man_FirstBoardCheck.ManualQty, Man_FirstBoardCheck.PassQty, Man_FirstBoardCheck.FailQty,
            Man_FirstBoardCheck.MissQty, Man_FirstBoardCheck.IsForceFinish, Man_FirstBoardCheck.FinishedBy,
            Man_FirstBoardCheck.FinishedDate, Man_FirstBoardCheck.XYCode, Man_FirstBoardCheck.OptionCode,
            Man_FirstBoardCheck.CheckTime, Man_FirstBoardCheck.Barcode, Man_FirstBoardCheck.RQty,
            Man_FirstBoardCheck.CQty, Man_FirstBoardCheck.LQty, Man_FirstBoardCheck.DQty, Man_FirstBoardCheck.BQty,
            Man_FirstBoardCheck.OQty, Man_FirstBoardCheck.SmdQty, Man_FirstBoardCheck.NoSmdQty,
            Man_FirstBoardCheck.IsQACheck, Man_FirstBoardCheck.QAChecker, Man_FirstBoardCheck.QACheckTime,
            Man_FirstBoardCheck.Ver, Man_FirstBoardCheck.IsLot, Man_FirstBoardCheck.TestType,
            Man_FirstBoardCheck.ShiftType, Man_FirstBoardCheck.LotQty, Man_FirstBoardCheck.Genelifetime
    FROM    Man_FirstBoardCheck
    WHERE   Man_FirstBoardCheckId = @I_PKId;
    RETURN 0;

END;


