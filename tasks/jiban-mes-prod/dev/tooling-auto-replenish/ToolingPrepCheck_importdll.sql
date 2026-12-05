-- 需求5：工装准备情况核对（TPCK）—— 补 ScriptImportDll
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 为什么报 "命名空间 Microsoft 中不存在类型或命名空间名称 Office"：
--   ObjectScript 里 using Excel = Microsoft.Office.Interop.Excel;
--   但 MESTxnObject.ScriptImportDll 是空串，客户端编译时不引用这个程序集 → 找不到命名空间。
--   参照对象（总装 SnBatchQuery / 基板 Import SMTTool、Import SMTMount、Import SMTCapacity、
--   ImportSMTCapacity）全都填了 Microsoft.Office.Interop.Excel.dll。
--
-- ⚠️ 客户端要重新登入才生效。

UPDATE dbo.MESTxnObject
SET ScriptImportDll = N'Microsoft.Office.Interop.Excel.dll'
WHERE MESTxnObjectName = N'ToolingPrepCheck'
  AND ISNULL(ScriptImportDll, N'') = N'';
GO

-- 自检
SELECT RTRIM(MESTxnObjectName) AS ObjName,
       RTRIM(ISNULL(ScriptImportDll, N'(空)')) AS ImportDll,
       LEN(ISNULL(ObjectScript, N'')) AS ScriptLen,
       RTRIM(ISNULL(UIStyle, N'(空)')) AS UIStyle
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'ToolingPrepCheck';
GO
