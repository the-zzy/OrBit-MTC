-- ====================================================
-- STSQ「C料库存更新查询」挂菜单：加入「Q.WMS查询」菜单组
-- ====================================================
-- 目标库：基板正式 jiban-mes-prod（172.16.9.111 / OrBitXIZC）
-- 菜单组：SMG100000228 = 'Q.WMS查询'
--        归属用户组 SUG1000001YN = 'SMT备料组'（13 人，CK1072 = SUR1000004LY 在其中）
--        ⚠ 2026-12-05 核查：正式库只有这一个「Q.WMS查询」菜单组，无同名歧义
-- 插件：PluginId = SPI10000034K（Plugin Query.dll，PluginCommand='STSQ '）
--        元对象 MTD1000002F1 = JBMLotAdjustRecordQuery /「STSP库存批号数量变更查询」
-- 背景：该插件在 SysMenu 里 0 行，从未挂到任何菜单组，因此 CK1072 打不开；
--        其元对象唯一字段组 MFG1000002XA、唯一方法 btnQuery 的 AccessCode 均为空串（无字段组/方法级限制）。
--
-- 走标准菜单项保存过程 dbo.SysMenuSaveData：@AccessList 收明文 '(0)'，
--   过程内部调 dbo.fn_EncryptString 加密后写库，不需要手工造加密签名。
--
-- 本版已按 GPT-6.2 Sol 审查意见加固：
--   1) 写入前校验目标库名、固定 PluginId、菜单组归属、用户组成员关系；
--   2) 去掉 NOLOCK；
--   3) 幂等：已有行必须符合预期（组/插件/序号/解密后权限），否则报错而不是当成成功跳过；
--   4) MenuSequence '12' 被占用则中止；
--   5) 取号失败、保存过程报错、写后校验不通过，一律 RAISERROR 并回滚；
--   6) 检查/写入/校验放在同一事务里。
--
-- 判据：末尾 SELECT 返回 1 行，MenuGroupId='SMG100000228'、AccessPlain='(0)'
-- 回滚：见 rollback_stsq.sql（按发布记录的 MenuId 删行）
-- ====================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @PluginIdTarget CHAR(12) = 'SPI10000034K',
        @MenuGroupTarget CHAR(12) = 'SMG100000228',
        @UserGroupTarget CHAR(12) = 'SUG1000001YN',
        @UserTarget CHAR(12) = 'SUR1000004LY',
        @SeqTarget CHAR(2) = '12';

BEGIN TRY
    BEGIN TRANSACTION;

    -- 1) 目标库校验：连错库直接中止
    IF DB_NAME() <> N'OrBitXIZC'
    BEGIN
        RAISERROR(N'当前库不是 OrBitXIZC，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 2) 插件校验：固定 PluginId，且命令确实是 STSQ
    DECLARE @cmd CHAR(5);
    SELECT @cmd = PluginCommand FROM dbo.SysPlugIn WITH (UPDLOCK, HOLDLOCK)
    WHERE PluginId = @PluginIdTarget;
    IF @cmd IS NULL OR RTRIM(@cmd) <> N'STSQ'
    BEGIN
        RAISERROR(N'插件 SPI10000034K 不存在或命令不是 STSQ，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 3) 菜单组归属校验：Q.WMS查询 必须归属 SUG1000001YN
    IF NOT EXISTS (SELECT 1 FROM dbo.SysMenuGroup WITH (UPDLOCK, HOLDLOCK)
                   WHERE MenuGroupId = @MenuGroupTarget AND UserGroupId = @UserGroupTarget)
    BEGIN
        RAISERROR(N'菜单组 SMG100000228 归属用户组不是 SUG1000001YN，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 4) 成员校验：CK1072 必须仍在该用户组内
    IF NOT EXISTS (SELECT 1 FROM dbo.SysUser_UserGroup WITH (UPDLOCK, HOLDLOCK)
                   WHERE UserId = @UserTarget AND UserGroupId = @UserGroupTarget)
    BEGIN
        RAISERROR(N'CK1072（SUR1000004LY）已不在 SUG1000001YN 组内，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 5) 序号校验：'32' 不能已被本组其它行占用
    IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
               WHERE MenuGroupId = @MenuGroupTarget AND MenuSequence = @SeqTarget
                 AND PlugInId <> @PluginIdTarget)
    BEGIN
        RAISERROR(N'菜单组 SMG100000228 内序号 12 已被占用，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 6) 幂等：已有 STSQ 菜单行时，必须与预期完全一致，否则报错
    IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
               WHERE PlugInId = @PluginIdTarget AND MenuGroupId = @MenuGroupTarget)
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
                   WHERE PlugInId = @PluginIdTarget AND MenuGroupId = @MenuGroupTarget
                     AND MenuSequence = @SeqTarget
                     AND dbo.fn_DecryptString(AccessList) = N'(0)')
        BEGIN
            PRINT N'>> 「Q.WMS查询」组下 STSQ 菜单行已存在且符合预期，跳过';
            ROLLBACK TRANSACTION;
            RETURN;
        END;
        RAISERROR(N'「Q.WMS查询」组下已有 STSQ 菜单行但配置与预期不符，需人工确认', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 7) 取主键 + 保存
    DECLARE @mid CHAR(12);
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysMenu', @PKID = @mid OUTPUT;
    IF @mid IS NULL OR LTRIM(@mid) = ''
    BEGIN
        RAISERROR(N'SysGetObjectPKId 取号失败，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    DECLARE @msg  NVARCHAR(MAX) = N'',
            @isNew BIT = 0,
            @errf NVARCHAR(100) = N'';

    EXEC dbo.SysMenuSaveData
         @I_ReturnMessage      = @msg  OUTPUT,
         @I_IsNewRow           = @isNew OUTPUT,
         @I_ExceptionFieldName = @errf OUTPUT,
         @I_LanguageId         = '1',
         @I_PlugInCommand      = N'STSQ',
         @I_OrBitUserId        = N'',
         @I_OrBitUserName      = N'OrBitAgent',
         @I_ResourceId         = N'',
         @I_ResourceName       = N'',
         @I_PKId               = @mid,
         @I_SourcePKId         = N'',
         @I_ParentPKId         = @MenuGroupTarget,  -- 菜单组 = Q.WMS查询（SMT备料组）
         @I_Parameter          = N'',
         @PlugInId             = @PluginIdTarget,
         @MenuSequence         = @SeqTarget,        -- 同组已用 01..11（11=机型维护），本项排 12
         @AccessList           = N'(0)',             -- 明文，与本组其它查询类菜单行一致
         @PluginName           = N'C料库存更新查询',
         @PluginCommand        = N'STSQ',
         @AccessCode           = N'';

    IF @isNew <> 1 OR ISNULL(@errf, N'') <> N'' OR (ISNULL(@msg, N'') <> N'' AND ISNULL(@msg, N'') <> N'0')
    BEGIN
        RAISERROR(N'SysMenuSaveData 未成功：msg=%s 异常字段=%s', 16, 1,
                  ISNULL(@msg, N'(空)'), ISNULL(@errf, N'(空)'));
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 8) 写后校验：唯一一行、菜单组/插件/序号/解密权限都对
    IF NOT EXISTS (SELECT 1 FROM dbo.SysMenu
                   WHERE MenuId = @mid AND MenuGroupId = @MenuGroupTarget
                     AND PlugInId = @PluginIdTarget AND MenuSequence = @SeqTarget
                     AND dbo.fn_DecryptString(AccessList) = N'(0)')
    BEGIN
        RAISERROR(N'写入后校验不通过，回滚', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    IF (SELECT COUNT(*) FROM dbo.SysMenu
        WHERE PlugInId = @PluginIdTarget AND MenuGroupId = @MenuGroupTarget) <> 1
    BEGIN
        RAISERROR(N'该组下 STSQ 菜单行不唯一，回滚', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    COMMIT TRANSACTION;
    PRINT N'>> 已挂菜单，MenuId=' + @mid + N'（回滚请用 rollback_stsq.sql 按此 MenuId 删行）';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT m.MenuId, m.MenuGroupId, mg.MenuGroupName, mg.UserGroupId,
       m.PlugInId, p.PluginCommand, p.PluginName, m.MenuSequence,
       dbo.fn_DecryptString(m.AccessList) AS AccessPlain
FROM   dbo.SysMenu m
LEFT JOIN dbo.SysMenuGroup mg ON mg.MenuGroupId = m.MenuGroupId
LEFT JOIN dbo.SysPlugIn p ON p.PluginId = m.PlugInId
WHERE  m.PlugInId = @PluginIdTarget AND m.MenuGroupId = @MenuGroupTarget;
