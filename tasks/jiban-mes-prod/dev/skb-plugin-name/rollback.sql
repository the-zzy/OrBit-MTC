-- 回滚：撤销 fix_plugin_command_and_multilang.sql 的两条改动
-- 目标库：jiban-mes-prod（测试库 jiban-mes-test 同理）
SET NOCOUNT ON;

-- 1) 删掉本次插入的插件多语言行（只删 Text1 = 'SMT Kitting Audit Report' 这一行，
--    库里同名 TextModule 的历史行不动）
DELETE FROM dbo.SysText
WHERE  TextOwner = N'[Public Text]'
AND    TextModule = (SELECT RTRIM(PluginId) FROM dbo.SysPlugIn WITH(NOLOCK)
                     WHERE RTRIM(PluginCommand) = N'SKBP')
AND    Text1 = N'SMT Kitting Audit Report';
PRINT N'>> 插件多语言行已删';

-- 2) 插件命令改回
UPDATE dbo.SysPlugIn
SET    PluginCommand = 'SKRP'
WHERE  RTRIM(PluginCommand) = 'SKBP';
PRINT N'>> 插件命令已改回 SKRP';
