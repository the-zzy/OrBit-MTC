-- =====================================================================
-- 需求10 · 09：把 TPDD 菜单加进「O.Engineer」菜单组（= SOP-03生产品质查询组）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：不新建用户组、不改用户归属，改为在 PZ3101 已有的
--   **查询组**里加菜单项。
--   PZ3101（TV IQC / SUR1000004LF）现有用户组：
--     SUG1000000V8「SOP-03生产品质查询组」→ 菜单组 SMG1000000WU「O.Engineer」（现有 5 个菜单）
--     SUG1000001S0「TV 原材料检验入库」  → 菜单组 SMG1000001UJ「检验入库」（25 个菜单）
--   本次加到「O.Engineer」（查询组）。
--
-- 影响面：菜单组 → 用户组 → 用户，**SOP-03生产品质查询组的全部用户**都会看到 TPDD，
--   不只是 PZ3101。
--
-- AccessList：不是用户名单，是**权限代码串**的加密值（dbo.fn_EncryptString），
--   现网两条 TPDD 菜单（SMU10000066B / SMU10000066C）解密后都是 "(0)"=完全控制，
--   本行沿用 "(0)"。
-- MenuSequence：O.Engineer 现有 1/2/4/5/6，本行取 "7 "。
--
-- 幂等：按（MenuGroupId + PlugInId）NOT EXISTS，重复执行不新增。
-- 取号：MenuId 走 dbo.SysGetObjectPKId。
-- 回滚：rollback/09-add-tpdd-menu-to-query-group-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @MenuGroupId CHAR(12) = 'SMG1000000WU';
DECLARE @PlugInId    CHAR(12) = 'SPI10000035E';
DECLARE @MenuId      CHAR(12) = '';
DECLARE @Rc          INT      = 0;

IF NOT EXISTS (SELECT 1 FROM dbo.SysMenu
               WHERE RTRIM(MenuGroupId) = RTRIM(@MenuGroupId)
                 AND RTRIM(PlugInId)    = RTRIM(@PlugInId))
BEGIN
    SET @Rc = 0;
    SET @MenuId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'SysMenu',
                                @PKID = @MenuId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@MenuId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，MenuId=%s，脚本中止（不写入空键）', 16, 1, @Rc, @MenuId);
        RETURN;
    END;

    INSERT INTO dbo.SysMenu (MenuId, MenuGroupId, PlugInId, MenuSequence, AccessList)
    VALUES (@MenuId, @MenuGroupId, @PlugInId, '7 ', dbo.fn_EncryptString(N'(0)'));

    PRINT N'已加菜单：MenuId=' + @MenuId;
END
ELSE
    PRINT N'该菜单组下已有 TPDD，未重复添加';

-- 核对：O.Engineer 菜单组现有菜单
SELECT RTRIM(m.MenuId) AS MenuId, m.MenuSequence, RTRIM(p.PluginCommand) AS Cmd, p.PluginName,
       CONVERT(NVARCHAR(200), dbo.fn_DecryptString(m.AccessList)) AS AccessListText, m.CreateDate
FROM   dbo.SysMenu m
LEFT JOIN dbo.SysPlugIn p ON p.PluginId = m.PlugInId
WHERE  RTRIM(m.MenuGroupId) = 'SMG1000000WU'
ORDER  BY m.MenuSequence;
