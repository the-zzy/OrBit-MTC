
-- =============================================
-- Author:		<HJKJ001>
-- Create date: <09 24 2023  4:30PM>
-- Description:	为Man_FirstBoardCheckItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Man_FirstBoardCheckItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  PCIPAddress, Man_FirstBoardCheckItem.FBCCode, Man_FirstBoardCheckItem.Position,
            Man_FirstBoardCheckItem.MaterialCode, Man_FirstBoardCheckItem.MaterialName,
            Man_FirstBoardCheckItem.LcrStandardValue, Man_FirstBoardCheckItem.LcrUnitCode,
            Man_FirstBoardCheckItem.LcrMaxValue, Man_FirstBoardCheckItem.LcrMinValue,
            Man_FirstBoardCheckItem.LcrCheckValue, Man_FirstBoardCheckItem.ResultType,
            Man_FirstBoardCheckItem.CheckResult, Man_FirstBoardCheckItem.Status, Man_FirstBoardCheckItem.Remarks,
            Man_FirstBoardCheckItem.Creator, Man_FirstBoardCheckItem.CreationDate, Man_FirstBoardCheckItem.LcrType,
            Man_FirstBoardCheckItem.Size, Man_FirstBoardCheckItem.IsSMD, Man_FirstBoardCheckItem.BoardId,
            Man_FirstBoardCheckItem.FailCause
    FROM    Man_FirstBoardCheckItem
    WHERE   Man_FirstBoardCheckItemId = @I_PKId;
    RETURN 0;

END;


