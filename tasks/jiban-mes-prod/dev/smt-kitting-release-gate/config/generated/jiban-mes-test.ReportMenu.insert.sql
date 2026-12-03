-- =============================================
-- Description:	SMT 套料检查报表 —— 菜单挂载（模板）
-- Remark:		挂法与 QUMR「上料记录查询」一致：**同一个菜单组、序号紧跟其后**。
--              2026-12-03 定的组：SUU10000023Q = B.Inquiry / 用户组「TV 通用查询组」，
--              QUMR 在该组序号 02 → 本插件排 03。
--              幂等：同组同插件已有挂载则不重复插。
--              占位符 SMU1000005F3 由 config/gen_config.py 按目标库实时计算。
-- =============================================

DECLARE @MenuId CHAR(12) = '';
DECLARE @PlugId CHAR(12) = '';

-- 插件按命令查，不硬编码 ID
SET @PlugId = '';
SELECT TOP 1 @PlugId = p.PluginId
FROM dbo.SysPlugIn p WITH (NOLOCK)
WHERE RTRIM(p.PluginCommand) = 'SKRP';
IF ISNULL(@PlugId, '') = ''
BEGIN
    -- 不报错：DryRun 演练时前一步会被回滚，插件本来就不存在；实装时若真没装插件也只提示
    PRINT N'提示：库里没有插件 SKRP，跳过菜单挂载（先执行 ReportMetadata 模板）';
    RETURN;
END;

IF NOT EXISTS ( SELECT 1 FROM dbo.SysMenu WITH (NOLOCK)
                WHERE RTRIM(MenuGroupId) = RTRIM('SUU10000023Q')
                AND   RTRIM(PlugInId) = RTRIM(@PlugId) )
BEGIN
    SET @MenuId = 'SMU1000005F3';
    INSERT INTO dbo.SysMenu (MenuId, MenuGroupId, PlugInId, MenuSequence)
    VALUES (@MenuId, 'SUU10000023Q', @PlugId, '03');
END;

SELECT m.MenuId, g.MenuGroupName, g.UserGroupId, ug.UserGroupName, m.MenuSequence,
       p.PluginId, RTRIM(p.PluginCommand) AS PluginCommand, p.PluginName
FROM   dbo.SysMenu m
JOIN   dbo.SysMenuGroup g ON RTRIM(g.MenuGroupId) = RTRIM(m.MenuGroupId)
LEFT JOIN dbo.SysUserGroup ug ON RTRIM(g.UserGroupId) = RTRIM(ug.UserGroupId)
JOIN   dbo.SysPlugIn p ON RTRIM(p.PluginId) = RTRIM(m.PlugInId)
WHERE  RTRIM(m.PlugInId) = RTRIM(@PlugId)
AND    RTRIM(m.MenuGroupId) = RTRIM('SUU10000023Q');
GO
