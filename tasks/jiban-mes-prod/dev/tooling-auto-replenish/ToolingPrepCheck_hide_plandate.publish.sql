-- 需求5：工装准备情况核对（TPCK）—— 隐藏页面上的「计划日期」输入框
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 理由（2026-12-09 现场确认）：现在的交互是
--   【导入并核对】→ 主网格出 7 天汇总 → 点主网格某一天 → 副网格出当天明细。
--   页面上的「计划日期」输入框没人用，多余。
--
-- 同时客户端 v3.1 已不再按这个参数过滤导入行（原来填了日期就只导那一天），
-- 隐藏后导入一律是 Excel 第一周（11/9~11/15）全量。
--
-- ⚠️ 客户端要重新登入才生效（参数可见性 + 新脚本）。

SET NOCOUNT ON;

UPDATE dbo.MESTxnObjectParameter
SET IsHidden = 1
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
                        WHERE MESTxnObjectName = N'ToolingPrepCheck')
  AND TxnParameterName = N'ToolingPlanDate';

PRINT N'>> 参数 ToolingPlanDate 已隐藏';
GO

-- 自检：参数可见性
SELECT RTRIM(TxnParameterName) AS ParamName,
       DataType,
       IsGrid,
       IsHidden,
       RTRIM(ISNULL(LinkToValueListParameter, N'')) AS CascadeTo
FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
                        WHERE MESTxnObjectName = N'ToolingPrepCheck')
ORDER BY ParameterSequence;
GO
