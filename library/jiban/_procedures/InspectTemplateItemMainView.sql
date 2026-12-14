
 

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       模板填写项 MainView
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateItemMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT
        InspectTemplateItemId, InspectTemplateId, Seq, GroupName, ItemCode, ItemName, ItemHint,
        InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2, Unit,
        IsRequired, HasOkNg, IsForceBillNG, SkipRangeCheck, CreateDate, ModifyDate, IsCancel
    FROM dbo.InspectTemplateItem WITH (NOLOCK)
    WHERE InspectTemplateItemId = @I_PKId;

    RETURN 0;
END;


