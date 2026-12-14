
-- =============================================
-- Author:		<HJKJ001>
-- Create date: <03 18 2023  5:19PM>
-- Description:	为FAInspection创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FAInspectionMainView]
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
                A.ManualJudgeQty,
                A.WorkLine,
                A.LEDQty2,
                A.ProdName,
                A.Resistance1,
                A.CheckResult,
                A.ReportID,
                A.Inductance,
                A.FailQty,
                A.Remark,
                A.SampleCode,
                A.PassRate,
                A.BoardSurface,
                A.Resistance2,
                A.UsedTime,
                A.CheckDate,
                A.ProdDesc,
                A.EmptySticker,
                A.AutoJudgeQty,
                A.Status,
                A.DCRQty,
                A.Reversion,
                A.Resistance3,
                A.Other,
                A.Mounting,
                A.PassQty,
                A.TotalQty,
                A.JobNum,
                A.LEDQty1,
				CASE B.FirstArtMethod WHEN 1 THEN N'首件仪' WHEN 2 THEN N'PDA' ELSE '' END Sources
			FROM        FAInspection A
			LEFT JOIN MO B WITH(NOLOCK)
			ON B.MOName = A.JobNum
			where FAInspectionId=@I_PKId
			return 0

END

