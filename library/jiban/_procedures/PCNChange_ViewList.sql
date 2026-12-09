-- =============================================
-- Create date: <2026.10.08>
-- Description:	<PCN变更 值列表：空字符串 / 中兴PCN变更>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[PCNChange_ViewList]
@QueryParameter nvarchar(100)=''
AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	SELECT '' AS PCNChange
	UNION ALL
	SELECT N'中兴PCN变更' AS PCNChange
	ORDER BY PCNChange
END
