-- =============================================
-- Author:		<1002950>
-- Create date: <05 21 2024 11:29AM>
-- Description:	为QC_FAI_Ins创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.QC_FAI_InsMainView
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
				QC_FAI_InsId,
				InsName,
				InsStates,
				InsDes,
				WorkcenterName,
				MOName,
				Inspector,
				InsDate
			FROM        QC_FAI_Ins
			INNER JOIN dbo.MO ON MO.MOId = QC_FAI_Ins.MOId
			INNER JOIN dbo.Workcenter ON Workcenter.WorkcenterId = QC_FAI_Ins.WorkcenterId
			where QC_FAI_InsId=@I_PKId
			return 0

END
