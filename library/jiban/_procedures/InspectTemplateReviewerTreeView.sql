
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       模板主管列表
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateReviewerTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_FiltCondition NVARCHAR(MAX) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	 
	IF ISNULL(@I_PKId , N'' )<>''
    BEGIN
        
		SELECT a.InspectTemplateReviewerId, a.InspectTemplateId, a.ReviewerCode, p.PersonName AS  ReviewerName, a.Seq, a.CreateDate, a.ModifyDate
		FROM dbo.InspectTemplateReviewer A WITH (NOLOCK) 
		INNER JOIN dbo.PersonInfo p ON p.PersonNumber = a.ReviewerCode
		WHERE IsCancel = 0   AND  InspectTemplateReviewerId = @I_PKId;
        RETURN 0;
    END;
	ELSE IF ISNULL(@I_ParentPKId , N'' )<>''
	BEGIN 
		
		SELECT a.InspectTemplateReviewerId, a.InspectTemplateId, a.ReviewerCode, p.PersonName AS  ReviewerName, a.Seq, a.CreateDate, a.ModifyDate
		FROM dbo.InspectTemplateReviewer A WITH (NOLOCK) 
		INNER JOIN dbo.PersonInfo p ON p.PersonNumber = a.ReviewerCode
		WHERE IsCancel = 0   AND InspectTemplateId = @I_ParentPKId 
		ORDER BY Seq, ReviewerCode;
		
        RETURN 0;
	END 
	ELSE 
	BEGIN 
	SELECT a.InspectTemplateReviewerId, a.InspectTemplateId, a.ReviewerCode, p.PersonName AS  ReviewerName, a.Seq, a.CreateDate, a.ModifyDate
	FROM dbo.InspectTemplateReviewer A WITH (NOLOCK) 
	INNER JOIN dbo.PersonInfo p ON p.PersonNumber = a.ReviewerCode
	WHERE IsCancel = 0  
	ORDER BY Seq, ReviewerCode;

    RETURN 0;
	END 
END;


