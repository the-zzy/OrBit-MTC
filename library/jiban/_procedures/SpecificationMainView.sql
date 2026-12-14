
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Specification主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SpecificationMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     
		dbo.SpecificationRoot.SpecificationName, dbo.Specification.SpecificationRootId, dbo.Specification.SpecificationRevision, dbo.Specification.IsActivity, 
		dbo.Specification.IsDefaultSpecification, dbo.Specification.IsMetadataFlowStep,dbo.Specification.IsGroupStep,dbo.Specification.IsCollectStep,
		dbo.Specification.IsAssemblyStep,dbo.Specification.IsTestStep,dbo.Specification.IsRework,dbo.Specification.IsDefectStep,
		dbo.Specification.IsIsolation,dbo.Specification.IsPrintStep,IsCheckUser,IsCheckResource,dbo.Specification.ModifyDate,
		dbo.Specification.SpecificationDescription,dbo.SOPRoot.SOPName + ' ' + dbo.SOP.SOPRevision AS SOPName , 
		dbo.Specification.DynamicSOP,dbo.Specification.SOPId, 
		dbo.Specification.MetadataId, dbo.SysMetadata.MetadataName, 
		dbo.Specification.HoldReasonGroupId, ReasonGroup_2.ReasonGroupName AS HoldReasonGroupName, dbo.Specification.LossReasonGroupId, 
		ReasonGroup_1.ReasonGroupName AS LossReasonGroupName, dbo.Specification.ReworkReasonGroupId, 
		dbo.ReasonGroup.ReasonGroupName AS ReworkReasonGroupName, ReasonGroup_3.ReasonGroupName AS MouldLossReasonGroupName, 
		dbo.Specification.MouldLossReasonGroupId, dbo.Specification.DataCollectEvent 
	FROM         dbo.ReasonGroup AS ReasonGroup_3 
	RIGHT OUTER JOIN dbo.Specification 
	INNER JOIN dbo.SpecificationRoot ON dbo.Specification.SpecificationRootId = dbo.SpecificationRoot.SpecificationRootId ON 
		ReasonGroup_3.ReasonGroupId = dbo.Specification.MouldLossReasonGroupId 
	LEFT OUTER JOIN dbo.ReasonGroup ON dbo.Specification.ReworkReasonGroupId = dbo.ReasonGroup.ReasonGroupId 
	LEFT OUTER JOIN dbo.ReasonGroup AS ReasonGroup_1 ON dbo.Specification.LossReasonGroupId = ReasonGroup_1.ReasonGroupId 
	LEFT OUTER JOIN dbo.ReasonGroup AS ReasonGroup_2 ON dbo.Specification.HoldReasonGroupId = ReasonGroup_2.ReasonGroupId 
	LEFT OUTER JOIN dbo.SysMetadata ON dbo.Specification.MetadataId = dbo.SysMetadata.MetadataId 
	LEFT OUTER JOIN dbo.SOPRoot 
	INNER JOIN dbo.SOP ON dbo.SOPRoot.SOPRootId = dbo.SOP.SOPRootId ON dbo.Specification.SOPId = dbo.SOP.SOPId
	WHERE     (dbo.Specification.SpecificationId = @I_PKId)
END









