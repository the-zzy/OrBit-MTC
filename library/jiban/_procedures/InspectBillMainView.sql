
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       SMT验收单 MainView
-- =============================================
CREATE PROCEDURE [dbo].[InspectBillMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT
        b.InspectBillId, b.InspectNo, RTRIM(b.InspectTemplateId) AS InspectTemplateId,
        ISNULL(NULLIF(LTRIM(RTRIM(b.TemplateName)), N''), t.TemplateName) AS TemplateName,
        b.BillStatus,
        CASE b.BillStatus
            WHEN N'Draft' THEN N'草稿'
            WHEN N'Pending' THEN N'待审核'
            WHEN N'Approved' THEN N'已通过'
            WHEN N'Returned' THEN N'已退回'
            ELSE b.BillStatus
        END AS BillStatusName,
		b.InspectorCode, p.PersonName AS InspectorName  ,b.AcceptDate,
        b.FinalResult,  b.CreateDate, b.ModifyDate , 
        b.ReviewerCode,  p1.PersonName AS ReviewerName, b.ReviewDate, b.ReviewRemark	
		,b.ReturnReason 
    FROM dbo.InspectBill b WITH (NOLOCK)
	INNER  JOIN dbo.PersonInfo p ON p.PersonNumber = b.InspectorCode 
	LEFT   JOIN dbo.PersonInfo p1 ON p.PersonNumber = b.ReviewerCode
    LEFT JOIN dbo.InspectTemplate t WITH (NOLOCK) ON t.InspectTemplateId = b.InspectTemplateId
    WHERE b.InspectBillId = @I_PKId;

    RETURN 0;
END;
