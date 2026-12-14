
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取表对象SysObject的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SysPluginMainView]
@I_PKId char(12)=''	--主键

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT PluginId,SysPlugIn.PluginCommand, SysPlugIn.PluginName, SysPlugIn.IsActivity, SysMetadata.MetadataName, SysPlugIn.PluginType, 
	SysParameter.ParameterDescription AS PluginTypeName, SysPlugIn.PluginFileName, SysPlugIn.PluginFileName AS PluginPhysicsFile, 
	SysPlugIn.IsUseWorkflow, SysPlugIn.WorkflowId, WorkflowRoot.WorkflowName + '/' + Workflow.WorkflowRevision as WorkflowName, 
	SysPlugIn.SOPId, SOPRoot.SOPName + '/' + SOP.SOPRevision AS SOPName, SysPlugIn.PluginImageURL, SysPlugIn.PluginParameter, 
	RTRIM(SysPlugIn.PluginCommand) + '.ico' AS PluginIcon, RTRIM(SysPlugIn.PluginCommand) + '.png' AS PluginPNG, SysPlugIn.MetadataId, 
	SysText.Text1, SysText.Text2, SysText.Text3, SysText.Text4, SysText.Text5, SysText.Text6, SysText.Text7, SysText.Text8 
	FROM Workflow 
	INNER JOIN WorkflowRoot ON Workflow.WorkflowRootId = WorkflowRoot.WorkflowRootId 
	RIGHT OUTER JOIN SysPlugIn ON Workflow.WorkflowId = SysPlugIn.WorkflowId 
	LEFT OUTER JOIN SOPRoot INNER JOIN SOP ON SOPRoot.SOPRootId = SOP.SOPRootId ON SysPlugIn.SOPId = SOP.SOPId 
	LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule 
	LEFT OUTER JOIN SysParameter ON SysPlugIn.PluginType = SysParameter.ParameterValue 
	LEFT OUTER JOIN SysMetadata ON SysPlugIn.MetadataId = SysMetadata.MetadataId 
	WHERE ParameterName='[OrBit File Type]' AND PluginId = @I_PKId

END