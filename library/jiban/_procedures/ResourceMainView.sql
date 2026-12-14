
-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.20>
-- Description:	<获取Resource的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[ResourceMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT  
		Resource.ResourceName, 
		Resource.ResourceDescription,
		Resource.IsActivity, 
		Resource.IsAutoGetIPAddress,
		Resource.IPAddress1, 
		Resource.IPAddress2, 
		Workcenter.WorkcenterId, 
		Workcenter.WorkcenterName, 
		Division.DivisionId, 
		Division.DivisionName,
		Resource.LatestActiveUser,
		Resource.LatestActivePlugin ,
		Resource.LatestActiveDate 			
	FROM         Resource 
	LEFT OUTER JOIN Division ON Resource.DivisionId = Division.DivisionId 
	LEFT OUTER JOIN Workcenter ON Resource.WorkcenterId = Workcenter.WorkcenterId
	WHERE     (ResourceId = @I_PKId)
END

