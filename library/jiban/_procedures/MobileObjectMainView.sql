
-- =============================================
-- Author:		<administrator>
-- Create date: <11 18 2011 11:55AM>
-- Description:	为MobileObject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MobileObjectMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.MobileObject.MobileObjectName, dbo.MobileObject.MobileObjectDesc, dbo.MobileObject.IsActivity, dbo.MobileObject.ColumnCount, dbo.MobileObject.FieldWidth, 
					  dbo.MobileObject.FieldSpace, dbo.MobileObject.AccessCode,dbo.MobileObject.MsgCount, dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, 
					  dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8
			FROM         dbo.MobileObject INNER JOIN
					  dbo.SysText ON dbo.MobileObject.MobileObjectName = dbo.SysText.TextModule
			where MobileObjectId=@I_PKId
			return 0

END