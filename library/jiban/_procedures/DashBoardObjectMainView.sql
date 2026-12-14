


-- =============================================
-- Author:		<neil>
-- Create date: <02 12 2011 10:09AM>
-- Description:	为DashBoardObject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DashBoardObjectMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.DashBoardObject.DashBoardGroupID, dbo.DashBoardObject.DashBoardObjectName,dbo.DashBoardObject.ObjectSequence,dbo.DashBoardObject.IsVisibleBorder,dbo.DashBoardObject.DashBoardDescription,
              dbo.DashBoardObject.ChartNo, dbo.DashBoardObject.QueryProcedure, dbo.DashBoardObject.QueryCommand,
			  dbo.DashBoardObject.DisplayType, dbo.DashBoardObject.QuerySummaryField,dbo.DashBoardObject.ChartType, 
			  dbo.DashBoardObject.ChartType3D, dbo.DashBoardObject.IsLegend, dbo.DashBoardObject.IsSwapRowsAndColumns, dbo.DashBoardObject.IsHideColumn, 
			  dbo.DashBoardObject.HideColumn, dbo.DashBoardObject.StandardValue, dbo.DashBoardObject.WarningValue, dbo.DashBoardObject.IsVisibleTitle, 
			  dbo.DashBoardObject.EndValue, dbo.DashBoardObject.TickmarkInterValue, dbo.DashBoardObject.RedStartValue, dbo.DashBoardObject.OrangeStartValue, 
			  dbo.DashBoardObject.GreenStartValue, dbo.DashBoardObject.StartAngle, dbo.DashBoardObject.EndAngle, dbo.DashBoardObject.IsVisibleEndValue, 
			  dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8
			FROM         dbo.DashBoardObject INNER JOIN
			  dbo.SysText ON dbo.DashBoardObject.DashBoardObjectName = dbo.SysText.TextModule
			where DashBoardObjectId=@I_PKId
			return 0

 



END








