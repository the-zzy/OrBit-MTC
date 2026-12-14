
-- =============================================
-- Author:		<administrator>
-- Create date: <11 18 2011 11:55AM>
-- Description:	为MobileObjectParameter创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MobileObjectParameterMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT       dbo.MobileObjectParameter.MobileObjectId, dbo.MobileObjectParameter.ParameterSequence, 
						  dbo.MobileObjectParameter.MobileObjectParameterName, dbo.MobileObjectParameter.DataType, dbo.MobileObjectParameter.ControlLine, 
						  dbo.MobileObjectParameter.IsValueListUsage, dbo.MobileObjectParameter.IsGrid, dbo.MobileObjectParameter.ValueList, dbo.MobileObjectParameter.AccessCode, 
						  dbo.MobileObjectParameter.IsPicture,dbo.MobileObjectParameter.IsSplitLine, dbo.MobileObjectParameter.LinkToValueListParameter, dbo.MobileObjectParameter.IsMustInput, 
						  dbo.MobileObjectParameter.IsReadOnly, dbo.MobileObjectParameter.IsHidden, dbo.MobileObjectParameter.HiddenCondition, 
						  dbo.MobileObjectParameter.IsShowTime, dbo.MobileObjectParameter.IsSaveValueToLocal, dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, 
						  dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8
			FROM         dbo.MobileObjectParameter INNER JOIN
						  dbo.SysText ON dbo.MobileObjectParameter.MobileObjectParameterName = dbo.SysText.TextModule
			WHERE     (dbo.MobileObjectParameter.MobileObjectParameterId = @I_PKId)
		
			return 0

END