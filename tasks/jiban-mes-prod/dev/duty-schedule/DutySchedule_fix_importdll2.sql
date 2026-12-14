-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 修复三：ScriptImportDll 补上 UltraWinEditors
--   客户端脚本要用 UltraGrid 的列编辑器（日期日历 DropDownCalendar、
--   人员下拉 DropDownList），编辑器类型在 Infragistics4.Win.UltraWinEditors.v16.2.dll，
--   之前只列了 UltraWinGrid / Win / Shared 三个，编辑器程序集没进引用。
--   幂等：可重跑
-- =============================================

SET NOCOUNT ON;

DECLARE @oid CHAR(12) = N'';
SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'DutySchedule';

IF @oid = N''
BEGIN
    RAISERROR(N'找不到事务对象 DutySchedule，未执行', 16, 1);
    RETURN;
END;

UPDATE dbo.MESTxnObject
SET    ScriptImportDll = N'Infragistics4.Win.UltraWinGrid.v16.2.dll,Infragistics4.Win.UltraWinEditors.v16.2.dll,Infragistics4.Win.v16.2.dll,Infragistics4.Shared.v16.2.dll'
WHERE  MESTxnObjectId = @oid;

SELECT RTRIM(MESTxnObjectName) AS Obj,
       RTRIM(ISNULL(ScriptImportDll, N'')) AS ScriptImportDll,
       LEN(ObjectScript) AS ScriptLen,
       LEN(REPLACE(ObjectScript, NCHAR(13), N'')) AS NoCR_Len,
       CASE WHEN ObjectScript LIKE N'%' + NCHAR(13) + N'%' THEN N'CRLF' ELSE N'LF_only' END AS LineEnding
FROM   dbo.MESTxnObject WITH(NOLOCK)
WHERE  MESTxnObjectId = @oid;
GO
