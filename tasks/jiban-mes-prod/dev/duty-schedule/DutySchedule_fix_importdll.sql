-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 修复：MESTxnObject.ScriptImportDll 补 Infragistics 16.2 程序集
--
-- 背景（2026-12-14）：
--   最小脚本（只用 System + System.Windows.Forms）能执行，日志正常；
--   换回完整脚本（using Infragistics.Win.UltraWinGrid）后一行日志都没有
--   → 客户端编译失败、静默不执行。
--   库里用 `using Infragistics.Win.UltraWinGrid` 的只有 5 个对象，其中 3 个
--   ScriptImportDll 为空，不能证明客户端默认可引用 UltraGrid。
--   客户端目录里的 UltraGrid 只有 16.2 版：Infragistics4.Win.UltraWinGrid.v16.2.dll。
--
-- 格式：照库里既有写法，dll 文件名逗号分隔（客户端在自己目录下找）。
-- 幂等：可重跑
-- =============================================

SET NOCOUNT ON;

UPDATE dbo.MESTxnObject
SET    ScriptImportDll = N'Infragistics4.Win.UltraWinGrid.v16.2.dll,Infragistics4.Win.v16.2.dll,Infragistics4.Shared.v16.2.dll'
WHERE  MESTxnObjectName = N'DutySchedule';

SELECT RTRIM(MESTxnObjectName) AS ObjectName,
       RTRIM(ScriptImportDll)   AS ScriptImportDll,
       LEN(ISNULL(ObjectScript, N'')) AS ScriptLen
FROM   dbo.MESTxnObject WITH(NOLOCK)
WHERE  MESTxnObjectName = N'DutySchedule';
GO
