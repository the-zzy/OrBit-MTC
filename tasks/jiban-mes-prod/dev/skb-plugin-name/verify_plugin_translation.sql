SELECT p.PluginCommand, p.PluginId, t.SysTextId, t.Text1, t.Text2, t.Text3
FROM dbo.SysPlugIn AS p
LEFT JOIN dbo.SysText AS t ON t.TextModule = p.PluginId OR t.SysTextId = 'STXSKBP25120'
WHERE p.PluginCommand IN ('SKRP', 'SKBP') AND p.PluginName = N'SMT套料检查报表';
