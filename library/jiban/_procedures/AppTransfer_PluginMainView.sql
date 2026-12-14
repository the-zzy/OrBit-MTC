-- =============================================
-- Author:		<henry>
-- Create date: <06 23 2019 12:19PM>
-- Description:	为AppTransfer_Plugin创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AppTransfer_PluginMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	if  exists(SELECT   1 FROM    dbo.AppTransfer_Plugin INNER JOIN
				dbo.SysPlugIn ON dbo.AppTransfer_Plugin.PluginId = dbo.SysPlugIn.PluginId
				Where dbo.AppTransfer_Plugin.AppTransfer_PluginId=@I_PKId)
	begin
			SELECT  dbo.AppTransfer_Plugin.PluginId,
					'1-标准插件' as PType,
					dbo.SysPlugIn.PluginCommand, 
					dbo.SysPlugIn.PluginName, 
					dbo.SysPlugIn.PluginDescription, 
					dbo.SysPlugIn.PluginType, 
					dbo.SysPlugIn.PluginFileName, 
					dbo.AppTransfer_Plugin.CreateUserName, 
					dbo.AppTransfer_Plugin.CreateDate
			FROM    dbo.AppTransfer_Plugin INNER JOIN
                dbo.SysPlugIn ON dbo.AppTransfer_Plugin.PluginId = dbo.SysPlugIn.PluginId
			where dbo.AppTransfer_Plugin.AppTransfer_PluginId=@I_PKId
			return 0
	end
	else
	begin
			SELECT   AppTransfer_OrDroidPlugin.AppTransfer_OrDroidPluginId as PluginId, 
					'2-OrDroid插件' as PType,
					OrDroidPlugin.OrDroidPluginCommand as PluginCommand, 
					OrDroidPlugin.OrDroidPluginName as PluginName, 					
					OrDroidPlugin.OrDroidPluginDescription as PluginDescription, 
					OrDroidPlugin.OrDroidPluginType as PluginType, 
					OrDroidPlugin.OrDroidPluginFileName as PluginFileName,
					AppTransfer_OrDroidPlugin.CreateUserName, 
					AppTransfer_OrDroidPlugin.CreateDate
			FROM    AppTransfer_OrDroidPlugin INNER JOIN
					OrDroidPlugin ON AppTransfer_OrDroidPlugin.OrDroidPluginId = OrDroidPlugin.OrDroidPluginId
					where AppTransfer_OrDroidPluginId=@I_PKId
			return 0

	end

END