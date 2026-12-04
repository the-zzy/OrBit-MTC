--**==================================================------
--** SNBQ 挂菜单：加入「TV 品质查询」菜单组
--**==================================================------
--
-- 目标：总装正式 zongzhuang-mes-prod
-- 菜单组：SMG100000101 = 'B.Inquiry'，归属用户组 SUG1000000X6 = 'TV 品质查询'
--        （同一个 B.Inquiry 名称的菜单组有多个，靠 SysMenuGroup.UserGroupId 区分，
--          这里必须用 UserGroupId='TV 品质查询' 那一个，别拿 TV 通用查询组的）
--
-- 走标准菜单项 SaveData 过程 dbo.SysMenuSaveData：
--   它的 @AccessList 收的是**明文**，内部调 dbo.fn_EncryptString 加密后写库，
--   所以不需要手工造加密签名。
--   命名冲突检查（PlugInId + MenuGroupId 已有行）由过程自己判，SNBQ 目前无菜单行，不会冲突。
--
-- 幂等：同组已有 SNBQ 菜单行就跳过，不重复插。
--
-- 判据：应返回 1 行，MenuGroupId='SMG100000101'，AccessList 解密后='(0)'

DECLARE @oid CHAR(12);
SELECT @oid = PluginId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE RTRIM(PluginCommand) = N'SNBQ';

IF @oid IS NULL
BEGIN
    RAISERROR(N'库里没有插件 SNBQ，先发插件', 16, 1);
    RETURN;
END;

IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH(NOLOCK)
           WHERE PlugInId = @oid AND MenuGroupId = N'SMG100000101')
BEGIN
    PRINT N'>> 「TV 品质查询」组下已有 SNBQ 菜单行，跳过';
END
ELSE
BEGIN
    DECLARE @mid CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysMenu', @PKID = @mid OUTPUT;

    DECLARE @msg  NVARCHAR(MAX) = N'',
            @isNew BIT = 0,
            @errf NVARCHAR(100) = N'';

    EXEC dbo.SysMenuSaveData
         @I_ReturnMessage      = @msg  OUTPUT,
         @I_IsNewRow           = @isNew OUTPUT,
         @I_ExceptionFieldName = @errf OUTPUT,
         @I_LanguageId         = '1',
         @I_PlugInCommand      = N'SNBQ',
         @I_OrBitUserId        = N'',
         @I_OrBitUserName      = N'OrBitAgent',
         @I_ResourceId         = N'',
         @I_ResourceName       = N'',
         @I_PKId               = @mid,
         @I_SourcePKId         = N'',
         @I_ParentPKId         = N'SMG100000101',   -- 菜单组 = TV 品质查询
         @I_Parameter          = N'',
         @PlugInId             = @oid,
         @MenuSequence         = N'22',
         @AccessList           = N'(0)',             -- 明文，与本组其它菜单行一致
         @PluginName           = N'SN批量查询MES并回填Excel',
         @PluginCommand        = N'SNBQ',
         @AccessCode           = N'';

    PRINT N'>> SysMenuSaveData 返回：' + ISNULL(@msg, N'(空)') + N'  异常字段=' + ISNULL(@errf, N'(空)');
END;

SELECT m.MenuId, m.MenuGroupId, mg.MenuGroupName, mg.UserGroupId,
       m.PlugInId, p.PluginCommand, p.PluginName, m.MenuSequence,
       dbo.fn_DecryptString(m.AccessList) AS AccessPlain
FROM   dbo.SysMenu m WITH(NOLOCK)
LEFT JOIN dbo.SysMenuGroup mg WITH(NOLOCK) ON mg.MenuGroupId = m.MenuGroupId
LEFT JOIN dbo.SysPlugIn p WITH(NOLOCK) ON p.PluginId = m.PlugInId
WHERE  m.PlugInId = @oid AND m.MenuGroupId = N'SMG100000101';
GO
