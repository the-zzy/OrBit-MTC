
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       验收单列表
-- =============================================
CREATE PROCEDURE [dbo].[InspectBillTreeView]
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

    IF ISNULL(@I_PKId,'')<> N''
    BEGIN
        SELECT
             b.InspectBillId, b.InspectNo, t.TemplateName,
			--b.BillStatus,
			CASE b.BillStatus
				WHEN N'Draft' THEN N'草稿'
				WHEN N'Pending' THEN N'待审核'
				WHEN N'Approved' THEN N'已通过'
				WHEN N'Returned' THEN N'已退回'
				ELSE b.BillStatus
			END AS BillStatusName,
			b.FinalResult,
			p.PersonName,
			b.AcceptDate,  b.ModifyDate 
        FROM dbo.InspectBill b WITH (NOLOCK)
        INNER JOIN dbo.InspectTemplate t WITH (NOLOCK) ON t.InspectTemplateId = b.InspectTemplateId
		INNER  JOIN dbo.PersonInfo p ON p.PersonNumber = b.InspectorCode
        WHERE b.InspectBillId = @I_PKId;
        RETURN 0;
    END;

    SELECT
        b.InspectBillId, b.InspectNo, t.TemplateName,
		--b.BillStatus,
        CASE b.BillStatus
            WHEN N'Draft' THEN N'草稿'
            WHEN N'Pending' THEN N'待审核'
            WHEN N'Approved' THEN N'已通过'
            WHEN N'Returned' THEN N'已退回'
            ELSE b.BillStatus
        END AS BillStatusName,
		b.FinalResult,
		p.PersonName,
        b.AcceptDate,  b.ModifyDate 
    FROM dbo.InspectBill b WITH (NOLOCK)
    INNER JOIN dbo.InspectTemplate t WITH (NOLOCK) ON t.InspectTemplateId = b.InspectTemplateId
	INNER  JOIN dbo.PersonInfo p ON p.PersonNumber = b.InspectorCode
    WHERE b.IsCancel = 0
    ORDER BY b.CreateDate DESC;

    RETURN 0;
END;
