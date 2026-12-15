-- =============================================
-- Description:	SKD 成品订单查询 —— 菜单挂载（模板）
-- Remark:		菜单组：SKD查询组 / 用户组：SKD专线使用扫码出库（与 SKDQ、PWUQ 等查询报表同组）。
--              ⚠️ 库里有两个同名「SKD查询组」，按 UserGroupName 锁定目标组。
--              走平台标准过程 SysMenuSaveData 建菜单（AccessList 明文 (0)），幂等：
--              同组同插件已有挂载则跳过。占位符 SMU10000066J 由 gen_config.py 实时取号。
-- =============================================

DECLARE @MenuId CHAR(12) = '';
DECLARE @MenuGroupId CHAR(12) = '';
DECLARE @PlugId CHAR(12) = '';
DECLARE @MenuSeq CHAR(2) = '';
DECLARE @Msg NVARCHAR(MAX) = N'';
DECLARE @IsNew BIT = 0;
DECLARE @ErrFld NVARCHAR(100) = N'';
DECLARE @Ret INT = 0;

-- 插件按命令查，不硬编码 ID
SET @PlugId = '';
SELECT TOP 1 @PlugId = PluginId
FROM dbo.SysPlugIn WITH (NOLOCK)
WHERE RTRIM(PluginCommand) = 'SKD19';
IF ISNULL(@PlugId, '') = ''
BEGIN
    PRINT N'提示：库里没有插件 SKD19，跳过菜单挂载（先执行 ReportMetadata 模板）';
    RETURN;
END;

-- 按菜单组名 + 归属用户组锁定唯一菜单组
SET @MenuGroupId = '';
SELECT TOP 1 @MenuGroupId = mg.MenuGroupId
FROM dbo.SysMenuGroup mg WITH (NOLOCK)
JOIN dbo.SysUserGroup ug WITH (NOLOCK) ON RTRIM(ug.UserGroupId) = RTRIM(mg.UserGroupId)
WHERE mg.MenuGroupName = N'SKD查询组'
  AND ug.UserGroupName = N'SKD专线使用扫码出库';
IF ISNULL(@MenuGroupId, '') = ''
BEGIN
    RAISERROR(N'找不到菜单组：SKD查询组 / SKD专线使用扫码出库', 16, 1);
    RETURN;
END;

IF NOT EXISTS ( SELECT 1 FROM dbo.SysMenu WITH (NOLOCK)
                WHERE RTRIM(MenuGroupId) = RTRIM(@MenuGroupId)
                AND   RTRIM(PlugInId) = RTRIM(@PlugId) )
BEGIN
    -- 序号取同组当前最大数字后一位
    SET @MenuSeq = '';
    SELECT @MenuSeq = RIGHT('0' + CAST(ISNULL(MAX(TRY_CONVERT(INT, LTRIM(RTRIM(MenuSequence)))), 0) + 1 AS VARCHAR(2)), 2)
    FROM dbo.SysMenu WITH (NOLOCK)
    WHERE RTRIM(MenuGroupId) = RTRIM(@MenuGroupId)
      AND TRY_CONVERT(INT, LTRIM(RTRIM(MenuSequence))) IS NOT NULL;

    SET @MenuId = 'SMU10000066J';
    EXEC @Ret = dbo.SysMenuSaveData
         @I_ReturnMessage      = @Msg OUTPUT,
         @I_IsNewRow           = @IsNew OUTPUT,
         @I_ExceptionFieldName = @ErrFld OUTPUT,
         @I_PKId               = @MenuId,
         @I_ParentPKId         = @MenuGroupId,
         @PlugInId             = @PlugId,
         @MenuSequence         = @MenuSeq,
         @AccessList           = N'(0)',
         @PluginName           = N'SKD成品订单查询',
         @PluginCommand        = N'SKD19',
         @AccessCode           = N'';

    IF @Ret <> 0 OR @IsNew <> 1
    BEGIN
        DECLARE @ErrText NVARCHAR(500) = N'菜单挂载失败: Ret=' + CAST(@Ret AS NVARCHAR(10))
                                         + N' Msg=' + ISNULL(@Msg, N'') + N' ErrFld=' + ISNULL(@ErrFld, N'');
        THROW 50003, @ErrText, 1;
    END;
END;

SELECT m.MenuId, g.MenuGroupName, g.UserGroupId, ug.UserGroupName, m.MenuSequence,
       p.PluginId, RTRIM(p.PluginCommand) AS PluginCommand, p.PluginName,
       CONVERT(NVARCHAR(500), dbo.fn_DecryptString(m.AccessList)) AS AccessText
FROM   dbo.SysMenu m
JOIN   dbo.SysMenuGroup g ON RTRIM(g.MenuGroupId) = RTRIM(m.MenuGroupId)
LEFT JOIN dbo.SysUserGroup ug ON RTRIM(g.UserGroupId) = RTRIM(ug.UserGroupId)
JOIN   dbo.SysPlugIn p ON RTRIM(p.PluginId) = RTRIM(m.PlugInId)
WHERE  RTRIM(m.PlugInId) = RTRIM(@PlugId)
AND    RTRIM(m.MenuGroupId) = RTRIM(@MenuGroupId);
GO
