SET NOCOUNT ON;

/* 工装准备情况核对：隐藏【按天汇总】【当天明细】两个按钮
   —— 客户端 v2.6 的【导入并核对】导入完成后自动核对并直接刷两个网格，
      不再需要单独点这两个按钮。方法行保留（配置仍可查、以后要放开改 IsHidden 即可）。 */
UPDATE m
SET m.IsHidden = 1
FROM dbo.MESTxnObjectMethod m
INNER JOIN dbo.MESTxnObject o ON o.MESTxnObjectId = m.MESTxnObjectId
WHERE o.MESTxnObjectName = N'ToolingPrepCheck'
  AND m.MESTxnObjectMethodName IN (N'ToolingCheckSummary', N'ToolingCheckDetail');
GO

-- 自检
SELECT m.MESTxnObjectMethodName AS MethodName,
       m.MethodSequence AS Seq,
       m.IsHidden AS IsHidden,
       ISNULL(m.RefreshGridParameter, N'') AS RefreshGrid
FROM dbo.MESTxnObjectMethod m
INNER JOIN dbo.MESTxnObject o ON o.MESTxnObjectId = m.MESTxnObjectId
WHERE o.MESTxnObjectName = N'ToolingPrepCheck'
ORDER BY m.MethodSequence;
GO
