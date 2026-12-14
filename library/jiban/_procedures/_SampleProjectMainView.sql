-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取_SampleProject的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[_SampleProjectMainView] 
@I_PKId char(12)=''					--主键>>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     _SampleProject.ProjectName, _SampleProject.ProjectLeaderId, '' AS MembeSex, _SampleProjectMember.MemberName, _SampleProject.ProjectDescription, _SampleProject.ProjectDateFrom, 
                      _SampleProject.ProjectDateTo
FROM         _SampleProject LEFT OUTER JOIN
                      _SampleProjectMember ON _SampleProject.ProjectLeaderId = _SampleProjectMember.SampleProjectMemberId
	WHERE     (_SampleProject.SampleProjectId = @I_PKId)
END