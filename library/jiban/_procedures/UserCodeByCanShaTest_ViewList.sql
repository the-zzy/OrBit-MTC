


-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.05.27>
-- Description:	<取得掺沙实验项目>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[UserCodeByCanShaTest_ViewList] @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
    -- SET NOCOUNT ON added to prevent extra result sets from
    -- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

    SELECT
        UserCode.UserCodeName TestItemName
    FROM UserCode
    WHERE ParentUserCodeId = 'URC1000002RL'
    ORDER BY UserCode.UserCodeName

END



