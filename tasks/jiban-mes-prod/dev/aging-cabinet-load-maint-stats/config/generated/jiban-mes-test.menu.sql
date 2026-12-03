/* ============================================================
 * 老化柜负载维保统计 —— 菜单挂载 SysMenu（幂等）
 *
 * ⚠️ 执行前必须先把下面两个变量填上（脚本不会猜）：
 *
 *   @MenuGroupId  目标菜单组的 MenuGroupId（char 12）
 *                 查：SELECT TOP 50 MenuGroupId, MenuGroupName FROM dbo.SysMenuGroup WITH(NOLOCK) ORDER BY MenuGroupName;
 *                 基板常用：B.Inquiry（通用查询）、J.WareHouse（基板仓库）、01.SMT（SMT 上料）
 *   @MenuSequence 同组内的顺序号（char 2，**按字符串排序**）
 *                 查：SELECT TOP 50 MenuSequence, PlugInId FROM dbo.SysMenu WITH(NOLOCK) WHERE MenuGroupId = N'<组Id>';
 *                 插在末位时要看清同组现有值再定
 *
 * @MenuGroupId 留空 → 本脚本**只打印提示，不插入**（避免挂错组）。
 *
 * ⚠️ AccessList 是 varbinary 加密签名（每条菜单哈希都不同），**脚本造不出**。
 *    本脚本只建菜单行；**可见权限必须客户端补**：
 *    客户端「插件管理」给该菜单项分配权限（生成 AccessList）→ 重新登入。
 *
 * 幂等：按 (MenuGroupId + PlugInId) 判断，重跑不产生重复行。
 * ============================================================ */

SET NOCOUNT ON;

DECLARE @MenuGroupId  CHAR(12) = N'';      -- ← 执行前填：目标菜单组 MenuGroupId
DECLARE @MenuSequence CHAR(2)  = N'99';    -- ← 执行前填：同组内顺序号

DECLARE @PluginId CHAR(12) = '';
SELECT TOP 1 @PluginId = PluginId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'ACLWB';

IF ISNULL(@PluginId, '') = ''
BEGIN
    RAISERROR(N'插件 ACLWB 不存在，请先执行元对象脚本', 16, 1);
    RETURN;
END;

IF ISNULL(@MenuGroupId, '') = ''
BEGIN
    PRINT N'[跳过] @MenuGroupId 未填：不插入菜单行。查 SysMenuGroup 选定组后重跑。';
    RETURN;
END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysMenu WITH(NOLOCK)
               WHERE MenuGroupId = @MenuGroupId AND PlugInId = @PluginId)
BEGIN
    INSERT INTO dbo.SysMenu (MenuId, MenuGroupId, PlugInId, MenuSequence, AccessList, CreateDate)
    VALUES ('SMU1000005F2', @MenuGroupId, @PluginId, @MenuSequence, NULL, GETDATE());
    PRINT N'[完成] 菜单行已插入（权限 AccessList 仍为 NULL，需在客户端补）';
END
ELSE
BEGIN
    PRINT N'[跳过] 该组下已有本插件的菜单行';
END;

/* 回读判据 */
SELECT TOP 20 m.MenuId, m.MenuGroupId, g.MenuGroupName, m.PlugInId, m.MenuSequence,
       CASE WHEN m.AccessList IS NULL THEN N'待客户端补权限' ELSE N'已有权限' END AS AccessState
FROM dbo.SysMenu m WITH(NOLOCK)
LEFT JOIN dbo.SysMenuGroup g WITH(NOLOCK) ON g.MenuGroupId = m.MenuGroupId
WHERE m.PlugInId = @PluginId
ORDER BY m.MenuGroupId, m.MenuSequence;
