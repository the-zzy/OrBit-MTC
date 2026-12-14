
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2009.4.20>
-- Description:	<获取SpecificationGroup的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SpecificationGroupMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     dbo.SpecificationGroup.SpecificationGroupName,dbo.SpecificationGroup.SpecificationGroupDesc,modifydate
	FROM         dbo.SpecificationGroup
	WHERE     (dbo.SpecificationGroup.SpecificationGroupId = @I_PKId)
END

