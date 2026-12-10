
CREATE PROCEDURE [dbo].[ToolingToolType_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

    SELECT DISTINCT
           u.UserCodeId   AS ToolTypeId,
           u.UserCodeName AS ToolType
    FROM dbo.UserCode u WITH(NOLOCK)
    INNER JOIN (
        SELECT DISTINCT CONVERT(VARCHAR(12), ToolTypeId) AS ToolTypeId
        FROM dbo.ToolManage WITH(NOLOCK)
        WHERE LTRIM(ISNULL(ToolTypeId, N'')) <> N''
    ) t ON t.ToolTypeId = u.UserCodeId
    ORDER BY u.UserCodeName;

    RETURN 0;
END;
