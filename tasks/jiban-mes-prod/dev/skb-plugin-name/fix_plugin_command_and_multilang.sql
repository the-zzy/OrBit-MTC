-- =====================================================================
-- 目标库：jiban-mes-prod（172.16.9.111, MTCS036 OrBitXIZC）
--   测试库：jiban-mes-test（192.168.0.21, MTCS0021 JIBAN）
-- 用途：修正 SMT 套料检查报表插件的两处问题
--   1) 插件命令打错：SKRP → SKBP（用户 2026-12-05 确认）
--   2) 插件多语言翻译区为空：缺 TextModule = SysPlugIn.PluginId 那一行
--
-- 口径（来自 dbo.SysPluginMainView 源码）：
--   LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule
--   → 关联键是插件主键 PluginId，不是 PluginCommand / PluginName / PluginDescription
--
-- 幂等：可重跑。已存在 SKBP 或已存在多语言行时不重复写。
-- 回滚：见 rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @OldCmd CHAR(5) = 'SKRP';
DECLARE @NewCmd CHAR(5) = 'SKBP';

-- Step 0 前置：目标命令不能已被别的插件占用
IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH(NOLOCK) WHERE RTRIM(PluginCommand) = RTRIM(@NewCmd))
BEGIN
    RAISERROR(N'插件命令 SKBP 已被占用，停止执行', 16, 1);
    RETURN;
END

-- Step 1 改插件命令（char(5)，不足补尾空格由客户端 RTRIM 处理）
UPDATE dbo.SysPlugIn
SET    PluginCommand = @NewCmd
WHERE RTRIM(PluginCommand) = RTRIM(@OldCmd);
PRINT N'>> 插件命令已改：SKRP → SKBP';

-- Step 2 补插件多语言行（TextModule = PluginId）
DECLARE @PluginId NVARCHAR(12);
SELECT @PluginId = RTRIM(PluginId)
FROM   dbo.SysPlugIn WITH(NOLOCK)
WHERE  RTRIM(PluginCommand) = RTRIM(@NewCmd);

IF @PluginId IS NULL
BEGIN
    RAISERROR(N'找不到插件 SKBP，停止执行', 16, 1);
    RETURN;
END

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK) WHERE TextModule = @PluginId)
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl,
                             Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8,
                             CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', @PluginId, N'',
            N'SMT Kitting Audit Report', N'SMT套料检查报表', N'SMT套料檢查報表',
            N'', N'', N'', N'', N'', GETDATE(), 0);
    PRINT N'>> 插件多语言行已插入（TextModule = PluginId）';
END
ELSE
    PRINT N'>> 插件多语言行已存在，跳过';

-- Step 3 复核（照 MainView 的关联方式）
SELECT p.PluginCommand, p.PluginName, RTRIM(p.PluginId) AS PluginId,
       t.Text1, t.Text2, t.Text3
FROM   dbo.SysPlugIn p LEFT OUTER JOIN dbo.SysText t ON p.PluginId = t.TextModule
WHERE  RTRIM(p.PluginCommand) = RTRIM(@NewCmd);
