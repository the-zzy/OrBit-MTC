DELETE t
FROM dbo.SysText AS t
JOIN dbo.SysPlugIn AS p ON p.PluginId = t.TextModule
WHERE t.SysTextId = 'STXSKBP25120'
  AND p.PluginCommand IN ('SKRP', 'SKBP')
  AND p.PluginName = N'SMT套料检查报表'
  AND t.TextOwner = N'[Public Text]'
  AND t.Text1 = N'SMT Kitting Audit Report'
  AND t.Text2 = N'SMT套料检查报表'
  AND t.Text3 = N'SMT套料檢查報表';
