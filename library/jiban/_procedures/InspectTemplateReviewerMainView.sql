 

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       模板主管 MainView
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateReviewerMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;


	SELECT a.InspectTemplateReviewerId, a.InspectTemplateId, a.ReviewerCode, p.PersonName AS  ReviewerName, a.Seq, a.CreateDate, a.ModifyDate
	FROM dbo.InspectTemplateReviewer A WITH (NOLOCK) 
	INNER JOIN dbo.PersonInfo p ON p.PersonNumber = a.ReviewerCode
	WHERE IsCancel = 0  
    AND  InspectTemplateReviewerId = @I_PKId;
	  

    RETURN 0;
END;


