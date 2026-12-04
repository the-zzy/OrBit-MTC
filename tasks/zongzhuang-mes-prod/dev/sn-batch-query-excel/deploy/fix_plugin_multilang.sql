--**==================================================------
--** 插件多语言翻译（SNBQ）—— 按 dev-plugin 技能 §3.1 的口径补齐
--**==================================================------
--
-- 客户端插件管理页底部「插件多语言翻译」区读的是 SysText 里
--   TextModule = SysPlugIn.PluginId（插件主键 SPI100000xxx）那一行
--   —— 口径来自 dbo.SysPluginMainView 源码：
--        LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule
--   不是 PluginName、不是 PluginDescription、不是元对象名。
--
-- 2026-12-03 那版按 TextModule = PluginName（「SN批量查询MES并回填Excel」）插了一行，
-- 关联键错了，客户端读不到；库里 TextModule='SnBatchQuery' 那行是对象标题用的，也无关。
-- 旧行保留不动（无害），本脚本只保证 PluginId 那一行存在且三列写全。
--
-- Text1 = 英文名 / Text2 = 简体中文 / Text3 = 繁体中文（三个都要填）
--
-- 幂等：按 PluginCommand 查主键（不硬编码）；不存在则 INSERT，存在则 UPDATE。
--       主键用 NEWID() 派生 —— 不用 SysTextSaveModuleValue（它内部取号序列落后，会撞主键）。
--
-- 执行库：zongzhuang-mes-prod / zongzhuang-mes-test 均可（同一份脚本）
--
-- Reference: .claude/skills/dev-plugin/SKILL.md §3.1

DECLARE @PluginId NVARCHAR(12);

SELECT @PluginId = RTRIM(PluginId)
FROM   dbo.SysPlugIn WITH(NOLOCK)
WHERE  RTRIM(PluginCommand) = N'SNBQ';

IF @PluginId IS NULL
    RAISERROR(N'找不到插件命令 SNBQ，无法写插件多语言翻译', 16, 1);
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextModule = @PluginId)
        INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl,
                                 Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8,
                                 CreateDate, Protected)
        VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', @PluginId, N'',
                N'SN Batch Query MES and Backfill Excel', N'SN批量查询MES并回填Excel', N'SN批量查詢MES並回填Excel',
                N'', N'', N'', N'', N'', GETDATE(), 0);
    ELSE
        UPDATE dbo.SysText
        SET    Text1 = N'SN Batch Query MES and Backfill Excel',
               Text2 = N'SN批量查询MES并回填Excel',
               Text3 = N'SN批量查詢MES並回填Excel'
        WHERE  TextModule = @PluginId;
END;
GO

-- 判据（照 MainView 的关联方式）：应返回 1 行，Text1/Text2/Text3 都非空
SELECT p.PluginCommand, p.PluginName, RTRIM(p.PluginId) AS PluginId, t.SysTextId, t.Text1, t.Text2, t.Text3
FROM   dbo.SysPlugIn p
LEFT OUTER JOIN dbo.SysText t ON p.PluginId = t.TextModule
WHERE  RTRIM(p.PluginCommand) = N'SNBQ';
GO
