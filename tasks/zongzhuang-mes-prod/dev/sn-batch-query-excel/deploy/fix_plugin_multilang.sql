--**==================================================------
--** 插件多语言翻译（SNBQ）—— 补齐客户端「插件多语言翻译」区
--**==================================================------
--
-- 问题：客户端插件管理页底部「插件多语言翻译」区整片空白。
-- 原因：那一区读 SysText 里 TextOwner='[Public Text]' + TextModule=插件中文名 那一行，
--       SNBQ 的 PluginName 是「SN批量查询MES并回填Excel」，该模块名下没有这行。
--       （库里已有的 TextModule='SnBatchQuery' 那行是对象标题用的，不是插件翻译。）
--
-- 口径：TextModule = SysPlugIn.PluginName 原样（不是插件命令 SNBQ）
--       Text1 = 英文名 / Text2 = 简体中文 / Text3 = 繁体中文
--
-- 幂等：用标准过程 SysTextSaveModuleValue，已存在则更新、不存在则插入。
--       主键由过程内部 SysGetObjectPKId 生成，不用手写 STX_ID（避免撞号）。
--
-- 执行库：zongzhuang-mes-prod / zongzhuang-mes-test 均可（同一份脚本）
--
-- Reference: .claude/skills/dev-plugin/SKILL.md §3.1

EXEC dbo.SysTextSaveModuleValue
     @TextModule = N'SN批量查询MES并回填Excel',
     @Text1     = N'SN Batch Query MES and Backfill Excel',
     @Text2     = N'SN批量查询MES并回填Excel',
     @Text3     = N'SN批量查詢MES並回填Excel';

-- 判据：应返回 1 行，Text1/Text2/Text3 都非空
SELECT SysTextId, TextOwner, TextModule, Text1, Text2, Text3
FROM   dbo.SysText WITH(NOLOCK)
WHERE  TextOwner = N'[Public Text]' AND TextModule = N'SN批量查询MES并回填Excel';
GO
