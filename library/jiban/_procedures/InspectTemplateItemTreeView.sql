
 

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       模板填写项列表
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateItemTreeView]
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
        SELECT InspectTemplateItemId, InspectTemplateId, Seq, GroupName, ItemCode, ItemName, ItemHint,
               InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2, Unit,
               IsRequired, HasOkNg, IsForceBillNG, SkipRangeCheck, CreateDate, ModifyDate
        FROM dbo.InspectTemplateItem WITH (NOLOCK)
        WHERE InspectTemplateItemId = @I_PKId;
        RETURN 0;
    END;

    SELECT InspectTemplateItemId, InspectTemplateId, Seq, GroupName, ItemCode, ItemName, ItemHint,
           InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2, Unit,
           IsRequired, HasOkNg, IsForceBillNG, SkipRangeCheck, CreateDate, ModifyDate
    FROM dbo.InspectTemplateItem WITH (NOLOCK)
    WHERE IsCancel = 0
      AND (@I_ParentPKId = N'' OR InspectTemplateId = @I_ParentPKId)
    ORDER BY Seq, ItemCode;

    RETURN 0;
END;


