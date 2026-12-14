
-- =============================================
-- Author:		<1001714>
-- Create date: <12 18 2019  8:55PM>
-- Description:	为ProcessRoute创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProcessRouteMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.ProductId, b.prdname AS ProductName, Workcenter, CompRhythm, BaseQty, StdRhythm, PlugInPerson, ControlKey,
            a.KText, FactoryCode, CommUsedTo, CommStatus, KeyDate, ProcessStep, a.CKSELKZ, TotalPerson, ManHour, BOMQty,
            PerHour, '' AS SMTSplit, a.BOMQty_S, a.BOMQty_J, a.BOMQty_W, Mat314, Mat317, a.SMTCompRhythm,
            a.SMTPlugInPerson, PlusQty, CompPrice, HourPrice, TranBoardTime, a.MiniBoard, '' AS PreProc, Prep1CoolingFin,
            Prep2RemoteControl, Prep3LEDLight, Prep4BOSA, Prep5SwitchCap, Prep6Jumper,b.WorkflowId,c.WorkflowName, '' AS IsOnLine, OnLine1Tape,
            OnLine2Split, OnLine3PackCase, OnLine4PlugIn, OnLine5PressComp, OnLine6RemoveCase, OnLine7FixBOSA,
            OnLine8Soldering, OnLine9AspectCheck, OnLine10AddGlue, OnLine11HighVol, OnLine12FirstTest, OnLine13FuncTest,
            OnLine14WriteMAC, OnLine15LoadTruck, OnLine16LineAssist, '' AS IsOffLine, Aging1AgingTest, OffLine1WIFITest,
            OffLine2HandPress, OffLine3Other, Other1FixAntenna, Other2MoveCapacitor, Other3SKDPack, IsUpload, UploadDesc,
            UploadDate
    FROM    ProcessRoute a ( NOLOCK )
    LEFT JOIN dbo.Product b ( NOLOCK ) ON b.ProductId = a.ProductId
	LEFT JOIN dbo.Workflowroot c (NOLOCK) ON c.DefaultWorkflowId = b.WorkflowId
    WHERE   ProcessRouteId = @I_PKId;
    RETURN 0;

END;









