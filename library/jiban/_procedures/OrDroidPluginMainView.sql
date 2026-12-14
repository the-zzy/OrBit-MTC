

-- =============================================
-- Author:		<henry>
-- Create date: <06 17 2016  8:57PM>
-- Description:	为OrDroidPlugin创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrDroidPluginMainView]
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
                OrDroidPluginCommand,
                OrDroidPluginName,
				OrDroidPluginType,
                OrDroidPluginDescription,
                IsActivity,
				IsHorizontal,
				IsPlaySound,
                OrDroidPluginFileName,
                ReportURL,
				RTRIM(OrDroidPluginCommand) + '.png' AS PluginPNG
				, SysText.Text1, 
                      SysText.Text2, SysText.Text3, SysText.Text4, SysText.Text5, SysText.Text6, SysText.Text7, SysText.Text8
			FROM        OrDroidPlugin LEFT OUTER JOIN
                      SysText ON OrDroidPlugin.OrDroidPluginId = SysText.TextModule
			where OrDroidPluginId=@I_PKId
			return 0

END

