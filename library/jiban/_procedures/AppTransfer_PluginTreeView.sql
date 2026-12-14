-- =============================================
-- Author:		<henry>
-- Create date: <06 23 2019 12:19PM>
-- Description:	为AppTransfer_Plugin创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AppTransfer_PluginTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_ParentPKId<>''
	begin
		select * from(
		SELECT   dbo.AppTransfer_Plugin.AppTransfer_PluginId, 
				'1-标准插件' as PType,
				dbo.SysPlugIn.PluginCommand, 
				dbo.SysPlugIn.PluginName, 
                dbo.SysPlugIn.PluginDescription, 
				dbo.SysPlugIn.PluginType, 
				dbo.SysPlugIn.PluginFileName
		FROM      dbo.AppTransfer_Plugin INNER JOIN
						dbo.SysPlugIn ON dbo.AppTransfer_Plugin.PluginId = dbo.SysPlugIn.PluginId
					where AppTransferId=@I_ParentPKId
		Union all
		SELECT   dbo.AppTransfer_OrDroidPlugin.AppTransfer_OrDroidPluginId as AppTransfer_PluginId, 
				'2-OrDroid插件' as PType,
				dbo.OrDroidPlugin.OrDroidPluginCommand as PluginCommand, 
                dbo.OrDroidPlugin.OrDroidPluginName as PluginName , 				
                dbo.OrDroidPlugin.OrDroidPluginDescription as PluginDescription,
				dbo.OrDroidPlugin.OrDroidPluginType as PluginType, 
				dbo.OrDroidPlugin.OrDroidPluginFileName as PluginFileName
		FROM      dbo.AppTransfer_OrDroidPlugin INNER JOIN
                dbo.OrDroidPlugin ON dbo.AppTransfer_OrDroidPlugin.OrDroidPluginId = dbo.OrDroidPlugin.OrDroidPluginId
					where AppTransferId=@I_ParentPKId
					) a order by PType,PluginCommand

		return 0
	end


	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			if  exists(SELECT   1 FROM    dbo.AppTransfer_Plugin INNER JOIN
				dbo.SysPlugIn ON dbo.AppTransfer_Plugin.PluginId = dbo.SysPlugIn.PluginId
				Where dbo.AppTransfer_Plugin.AppTransfer_PluginId=@I_PKId)
			begin
				SELECT   dbo.AppTransfer_Plugin.AppTransfer_PluginId, '1-标准插件' as PType, 
						dbo.SysPlugIn.PluginCommand, dbo.SysPlugIn.PluginName, 
						dbo.SysPlugIn.PluginDescription, dbo.SysPlugIn.PluginType, dbo.SysPlugIn.PluginFileName
				FROM    dbo.AppTransfer_Plugin INNER JOIN
				dbo.SysPlugIn ON dbo.AppTransfer_Plugin.PluginId = dbo.SysPlugIn.PluginId
				Where dbo.AppTransfer_Plugin.AppTransfer_PluginId=@I_PKId 
				return 0
			end
			else
			begin
				SELECT   dbo.AppTransfer_OrDroidPlugin.AppTransfer_OrDroidPluginId as AppTransfer_PluginId, 
				'2-OrDroid插件' as PType,
				dbo.OrDroidPlugin.OrDroidPluginCommand as PluginCommand, 
                dbo.OrDroidPlugin.OrDroidPluginName as PluginName , 				
                dbo.OrDroidPlugin.OrDroidPluginDescription as PluginDescription,
				dbo.OrDroidPlugin.OrDroidPluginType as PluginType, 
				dbo.OrDroidPlugin.OrDroidPluginFileName as PluginFileName
				FROM      dbo.AppTransfer_OrDroidPlugin INNER JOIN
                dbo.OrDroidPlugin ON dbo.AppTransfer_OrDroidPlugin.OrDroidPluginId = dbo.OrDroidPlugin.OrDroidPluginId
				Where dbo.AppTransfer_OrDroidPlugin.AppTransfer_OrDroidPluginId=@I_PKId 
				return 0 
			end

	end

END