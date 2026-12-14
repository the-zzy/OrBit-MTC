-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取_SampleProjectTask的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[_SampleProjectTaskMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
SELECT     dbo._SampleProjectTask.ProjectTaskName, dbo._SampleProjectTask.ProjectTaskSequence, 						
						dbo._SampleProjectTask.ProjectTaskDescription, 
                      dbo._SampleProjectTask.IsProjectTaskActivity, dbo._SampleProjectTask.ProjectTaskOwnerId, dbo._SampleProjectMember.MemberName, 
                      dbo._SampleProjectTask.ProjectTaskBudget, dbo._SampleProjectTask.ProjectTaskWorkingDay,
					  dbo._SampleProjectTask.DocumentA , dbo._SampleProjectTask.DocumentB,					  					  
					  dbo._SampleProjectTask.TestValueRange, 
                      dbo._SampleProjectTask.TestValueLength, dbo._SampleProjectTask.TestCharacterIncluded, dbo._SampleProjectTask.TestPassword, 
                      dbo._SampleProjectTask.TestReadOnly, dbo._SampleProjectTask.TestDate, dbo._SampleProjectTask.TestDateTime, 
                      dbo._SampleProjectTask.TestDefaultValue,dbo._SampleProjectTask.TestToUpper
FROM         dbo._SampleProjectTask LEFT OUTER JOIN
                      dbo._SampleProjectMember ON dbo._SampleProjectTask.ProjectTaskOwnerId = dbo._SampleProjectMember.SampleProjectMemberId
WHERE     (dbo._SampleProjectTask.SampleProjectTaskId = @I_PKId)
END