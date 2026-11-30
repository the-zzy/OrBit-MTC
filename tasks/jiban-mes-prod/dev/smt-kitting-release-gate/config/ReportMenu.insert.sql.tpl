-- =============================================
-- Description:	SMT 套料检查报表 —— 菜单挂载（模板，**待定用户组，暂不执行**）
-- Remark:		客户指定用户组/菜单组后，把下面的占位替换掉再跑。
--              挂载方式与普通查询插件一致：SysMenu 一行指向 SysPlugIn.PlugInId。
--
--              待填：
--                {{MENU_GROUP_ID}}  目标菜单组 SysMenuGroup.MenuGroupId
--                                   （基板 MES 常用：J.WareHouse / B.Inquiry / 01.SMT …）
--                {{MENU_SEQ}}       同组内的顺序号 SysMenu.MenuSequence（字符串，按大小排）
--                {{PLUG_ID}}        报表插件的 SysPlugIn.PluginId
--                                   ⚠️ 这个值**必须从已生成的** config/generated/{环境}.ReportMetadata.insert.sql
--                                      里把 SPI_ID 抄过来（同一个插件，不能另生成一个）
--
--              幂等：同组同插件已有挂载则不重复插。
-- =============================================

DECLARE @MenuId CHAR(12) = '';

IF NOT EXISTS ( SELECT 1 FROM dbo.SysMenu
                WHERE RTRIM(MenuGroupId) = RTRIM('{{MENU_GROUP_ID}}')
                AND   RTRIM(PlugInId) = RTRIM('{{PLUG_ID}}') )
BEGIN
    SET @MenuId = '{{SMU_ID}}';
    INSERT INTO dbo.SysMenu (MenuId, MenuGroupId, PlugInId, MenuSequence)
    VALUES (@MenuId, '{{MENU_GROUP_ID}}', '{{PLUG_ID}}', '{{MENU_SEQ}}');
END;

SELECT m.MenuId, g.MenuGroupName, ug.UserGroupName, a.ApplicationName, m.MenuSequence, p.PluginName
FROM   dbo.SysMenu m
JOIN   dbo.SysMenuGroup g ON RTRIM(m.MenuGroupId) = RTRIM(g.MenuGroupId)
JOIN   dbo.SysUserGroup ug ON RTRIM(g.UserGroupId) = RTRIM(ug.UserGroupId)
JOIN   dbo.SysApplication a ON RTRIM(ug.ApplicationId) = RTRIM(a.ApplicationId)
JOIN   dbo.SysPlugIn p ON RTRIM(m.PlugInId) = RTRIM(p.PlugInId)
WHERE  RTRIM(m.PlugInId) = RTRIM('{{PLUG_ID}}');
GO
