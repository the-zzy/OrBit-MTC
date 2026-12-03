--**==================================================------
--** 插件多语言翻译（SMTK）—— 补齐客户端「插件多语言翻译」区
--**==================================================------
--
-- 问题：客户端插件管理页底部「插件多语言翻译」区整片空白。
-- 原因：那一区读 SysText 里 TextOwner='[Public Text]' + TextModule=插件中文名 那一行，
--       SMTK 的 PluginName 是「（新）SMT套料核对」，该模块名下没有这行。
--
-- 口径：TextModule = SysPlugIn.PluginName 原样（不是插件命令 SMTK）
--       Text1 = 英文名 / Text2 = 简体中文 / Text3 = 繁体中文
--
-- 幂等：用标准过程 SysTextSaveModuleValue，已存在则更新、不存在则插入。
--
-- 执行库：jiban-mes-prod / jiban-mes-test 均可（同一份脚本）
--
-- Reference: .claude/skills/dev-plugin/SKILL.md §3.1

EXEC dbo.SysTextSaveModuleValue
     @TextModule = N'（新）SMT套料核对',
     @Text1     = N'New SMT Kitting Check',
     @Text2     = N'（新）SMT套料核对',
     @Text3     = N'（新）SMT套料核對';

-- 判据：应返回 1 行，Text1/Text2/Text3 都非空
SELECT SysTextId, TextOwner, TextModule, Text1, Text2, Text3
FROM   dbo.SysText WITH(NOLOCK)
WHERE  TextOwner = N'[Public Text]' AND TextModule = N'（新）SMT套料核对';
GO
