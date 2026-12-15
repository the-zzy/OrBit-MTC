--**==================================================------
--** SNBQ 挂菜单：加入「TV 通用查询组」菜单组
--**==================================================------
--
-- 目标：总装正式 zongzhuang-mes-prod
-- 用户：SH2000 (SUR1000003KE)，归属用户组 SUG1000000YE = 'TV 通用查询组'
-- 菜单组：SUU10000023Q = 'B.Inquiry'（UserId 组 SUG1000000YE，勿拿 TV 品质查询组的
--        SMG100000101，那个是另一个用户组）
--
-- 走标准菜单项 SaveData 过程 dbo.SysMenuSaveData（@AccessList 收明文，内部加密）。
-- 幂等：同组已有 SNBQ 菜单行就跳过。
-- 2026-12-15 已上线：MenuId=SMU10000066J，最终 MenuGroupId=SUU10000023Q，MenuSequence=64，
-- AccessList 解密='(0)'。注：SysMenuSaveData 当时把行写进了 SMG10000026L，已 UPDATE 改回。

DECLARE @oid CHAR(12);
SELECT @oid = PluginId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE RTRIM(PluginCommand) = N'SNBQ';

IF @oid IS NULL
BEGIN
    RAISERROR(N'库里没有插件 SNBQ，先发插件', 16, 1);
    RETURN;
END;

IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH(NOLOCK)
           WHERE PlugInId = @oid AND MenuGroupId = N'SUU10000023Q')
BEGIN
    PRINT N'>> 「TV 通用查询组」下已有 SNBQ 菜单行，跳过';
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
         @I_ParentPKId         = N'SUU10000023Q',   -- 菜单组 = TV 通用查询组 B.Inquiry
         @I_Parameter          = N'',
         @PlugInId             = @oid,
         @MenuSequence         = N'64',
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
WHERE  m.PlugInId = @oid AND m.MenuGroupId = N'SUU10000023Q';
GO
