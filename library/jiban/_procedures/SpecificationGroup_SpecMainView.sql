







-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2009.4.21>
-- Description:	<获取SpecificationGroup_Spec的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SpecificationGroup_SpecMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
		SELECT     TOP (100) PERCENT  
							  dbo.SpecificationGroup_Spec.SpecificationId,dbo.SpecificationRoot.SpecificationName + ' ' + dbo.Specification.SpecificationRevision AS SpecificationName, 
							  dbo.Specification.SpecificationDescription, dbo.SpecificationGroup_Spec.SpecificationSequence,SpecificationGroup_Spec.ModifyDate,SpecificationGroup_Spec.CreateDate 
		FROM         dbo.SpecificationGroup_Spec INNER JOIN
							  dbo.Specification ON dbo.SpecificationGroup_Spec.SpecificationId = dbo.Specification.SpecificationId INNER JOIN
							  dbo.SpecificationRoot ON dbo.Specification.SpecificationRootId = dbo.SpecificationRoot.SpecificationRootId
		WHERE     (dbo.SpecificationGroup_Spec.SpecificationGroup_SpecId = @I_PKId)
END








