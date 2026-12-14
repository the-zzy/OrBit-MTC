
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.17>
-- Description:       SMT托盘治具验收单列表 TreeView
-- =============================================
CREATE PROCEDURE [dbo].[SMTPalletFixtureAcceptTreeView]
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

    IF LTRIM(RTRIM(ISNULL(@I_PKId, N''))) <> N''
    BEGIN
        EXEC dbo.SMTPalletFixtureAcceptMainView @I_PKId = @I_PKId;
        RETURN 0;
    END;
	ELSE    IF LTRIM(RTRIM(ISNULL(@I_ParentPKId, N''))) <> N''
    BEGIN
		SELECT
			a.SMTPalletFixtureAcceptId,
			a.VendorName, a.FixtureName, a.ProductModel, a.AcceptQty, a.AcceptDate,
			a.FinalResult,
			CASE a.FinalResult
				WHEN N'Pass' THEN N'合格'
				WHEN N'Fail' THEN N'不合格'
				ELSE N''
			END AS FinalResultName,
			a.AcceptInspectorCode, a.CreateDate
		FROM dbo.SMTPalletFixtureAccept a WITH (NOLOCK)
		INNER JOIN dbo.ToolManage T ON T.ToolNumber=a.FixtureName
		WHERE a.IsCancel = 0 AND T.ToolManageId=@I_ParentPKId
		ORDER BY a.AcceptDate DESC, a.CreateDate DESC;

    END;
    SELECT
        a.SMTPalletFixtureAcceptId,
        a.VendorName, a.FixtureName, a.ProductModel, a.AcceptQty, a.AcceptDate,
        a.FinalResult,
        CASE a.FinalResult
            WHEN N'Pass' THEN N'合格'
            WHEN N'Fail' THEN N'不合格'
            ELSE N''
        END AS FinalResultName,
        a.AcceptInspectorCode, a.CreateDate
    FROM dbo.SMTPalletFixtureAccept a WITH (NOLOCK)
    WHERE a.IsCancel = 0
    ORDER BY a.AcceptDate DESC, a.CreateDate DESC;

    RETURN 0;
END;
