




-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2009.4.21>
-- Description:	<获取Specification_Resource的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[Specification_ResourceMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT     Specification_Resource.ResourceId, Resource.ResourceName, Resource.ResourceDescription
	FROM         Specification_Resource LEFT OUTER JOIN
						  Resource ON Specification_Resource.ResourceId = Resource.ResourceId
	WHERE     (Specification_Resource.Specification_ResourceId = @I_PKId)
END





