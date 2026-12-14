
 
--**==================================================------
--****************************************************------
--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新
--****************************************************------
--**==================================================------

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       SMT验收模板 MainView
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT
        InspectTemplateId, TemplateCode, TemplateName, FormNo, FormVersion,
        NoPrefix, PassText, FailText, IsActive, CreateDate, ModifyDate, IsCancel
    FROM dbo.InspectTemplate WITH (NOLOCK)
    WHERE InspectTemplateId = @I_PKId;

    RETURN 0;
END;


