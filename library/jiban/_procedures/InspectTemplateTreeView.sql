
 

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       SMT验收模板列表
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateTreeView]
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

    IF @I_PKId <> N''
    BEGIN
        SELECT InspectTemplateId, TemplateCode, TemplateName, FormNo, FormVersion,
               NoPrefix, PassText, FailText, IsActive, CreateDate, ModifyDate
        FROM dbo.InspectTemplate WITH (NOLOCK)
        WHERE InspectTemplateId = @I_PKId;
        RETURN 0;
    END;

    SELECT InspectTemplateId, TemplateCode, TemplateName, FormNo, FormVersion,
           NoPrefix, PassText, FailText, IsActive, CreateDate, ModifyDate
    FROM dbo.InspectTemplate WITH (NOLOCK)
    WHERE IsCancel = 0
    ORDER BY TemplateCode;

    RETURN 0;
END;


