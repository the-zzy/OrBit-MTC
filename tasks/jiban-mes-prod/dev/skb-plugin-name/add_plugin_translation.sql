SET NOCOUNT ON;
-- Run via scripts/sql_put.py, which manages the transaction.

DECLARE @PluginId varchar(12), @Matches int;
SELECT @PluginId = RTRIM(MIN(PluginId)), @Matches = COUNT(*)
FROM dbo.SysPlugIn WITH (UPDLOCK, HOLDLOCK)
WHERE PluginCommand IN ('SKRP', 'SKBP') AND PluginName = N'SMT套料检查报表';

IF @Matches <> 1
    THROW 51000, N'无法唯一识别 SMT套料检查报表插件', 1;

SELECT @Matches = COUNT(*)
FROM dbo.SysText WITH (UPDLOCK, HOLDLOCK)
WHERE TextModule = @PluginId;

IF @Matches = 0
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl,
                             Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8,
                             CreateDate, Protected)
    VALUES ('STXSKBP25120', N'[Public Text]', @PluginId, N'',
            N'SMT Kitting Audit Report', N'SMT套料检查报表', N'SMT套料檢查報表',
            N'', N'', N'', N'', N'', GETDATE(), 0);
ELSE IF @Matches <> 1 OR NOT EXISTS (
    SELECT 1 FROM dbo.SysText
    WHERE TextModule = @PluginId
      AND Text1 = N'SMT Kitting Audit Report'
      AND Text2 = N'SMT套料检查报表'
      AND Text3 = N'SMT套料檢查報表'
)
    THROW 51001, N'插件已有重复或不完整的翻译，请先核对现有记录', 1;

SELECT p.PluginCommand, p.PluginId, t.SysTextId, t.Text1, t.Text2, t.Text3
FROM dbo.SysPlugIn AS p
JOIN dbo.SysText AS t ON t.TextModule = p.PluginId
WHERE p.PluginId = @PluginId;

