-- 需求5：工装准备情况核对（TPCK）—— 插件多语言翻译（第三版，按 MainView 源码修正）
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 前两版错在哪：
--   v1 按 TextModule = SysPlugIn.PluginName 插行           → 翻译区空
--   v2 按 TextModule = SysPlugIn.PluginDescription 插行    → 翻译区还是空
--
-- 权威口径来自 dbo.SysPluginMainView（PLUG「插件管理」的 MainView）源码：
--     LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule
--   翻译行按 **TextModule = SysPlugIn.PluginId**（插件主键，SPI100000xxx）关联，
--   不是 PluginName、不是 PluginDescription。
--   v2 之所以"看着命中"，是按 PluginDescription 关联时 SysText 里碰巧有同名行
--   （那行是给元对象界面用的），跟插件翻译区无关。
--
-- 修法：插一行 TextModule = TPCK 的 PluginId，Text1/Text2/Text3 都填。
--   ⚠️ 主键自己用 NEWID 派生 —— SysTextSaveModuleValue 内部取号序列落后会撞已有行。
--
-- ⚠️ 客户端要重新登入才生效。

DECLARE @PluginId NVARCHAR(12);
SELECT @PluginId = RTRIM(PluginId) FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'TPCK';

IF ISNULL(@PluginId, N'') = N''
BEGIN
    RAISERROR(N'找不到插件 TPCK', 16, 1);
    RETURN;
END;

IF EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
           WHERE TextModule = @PluginId)
BEGIN
    /* 已有行：只补空缺，不覆盖 */
    UPDATE dbo.SysText
    SET Text1 = ISNULL(NULLIF(Text1, N''), N'Tooling Preparation Check'),
        Text2 = ISNULL(NULLIF(Text2, N''), N'工装准备情况核对'),
        Text3 = ISNULL(NULLIF(Text3, N''), N'工裝準備情況核對')
    WHERE TextModule = @PluginId
      AND (ISNULL(Text1, N'') = N'' OR ISNULL(Text2, N'') = N'' OR ISNULL(Text3, N'') = N'');
    PRINT N'>> 已有翻译行，只补空缺';
END
ELSE
BEGIN
    INSERT INTO dbo.SysText
    (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3,
     Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
    (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', @PluginId, N'',
     N'Tooling Preparation Check', N'工装准备情况核对', N'工裝準備情況核對',
     N'', N'', N'', N'', N'', GETDATE(), 0);
    PRINT N'>> 翻译行已新增，TextModule = ' + @PluginId;
END
GO

-- 自检：完全照 SysPluginMainView 的关联方式（PluginId = TextModule）
SELECT RTRIM(p.PluginCommand) AS Cmd,
       RTRIM(p.PluginName) AS PName,
       RTRIM(p.PluginId) AS PluginId,
       CASE WHEN t.SysTextId IS NULL THEN N'缺翻译行'
            WHEN ISNULL(t.Text1, N'') = N'' OR ISNULL(t.Text2, N'') = N'' OR ISNULL(t.Text3, N'') = N''
                 THEN N'三列有空'
            ELSE N'ok' END AS CheckResult,
       RTRIM(ISNULL(t.Text1, N'')) AS T1,
       RTRIM(ISNULL(t.Text2, N'')) AS T2,
       RTRIM(ISNULL(t.Text3, N'')) AS T3
FROM dbo.SysPlugIn p WITH(NOLOCK)
LEFT OUTER JOIN dbo.SysText t WITH(NOLOCK) ON p.PluginId = t.TextModule
WHERE p.PluginCommand = N'TPCK';
GO
