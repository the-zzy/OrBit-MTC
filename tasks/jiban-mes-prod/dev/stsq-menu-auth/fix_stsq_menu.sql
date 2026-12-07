-- ====================================================
-- 修复 STSQ「C料库存更新查询」对 CK1072 的授权：恢复被顶掉的 SKRP 菜单行 + 正确挂载 STSQ
-- ====================================================
-- 目标库：基板正式 jiban-mes-prod（172.16.9.111 / OrBitXIZC）
-- 背景（2026-12-07 复查）：
--   2026-12-05 09:52 的一次 Update 把 SysMenu 行 SMU1000005FX 的
--   PlugInId 由 SPI10000034M（SKRP「SMT套料检查报表」）改成 SPI10000034K（STSQ「C料库存更新查询」），
--   但 MenuGroupId 仍是 SUU10000023Q =「B.Inquiry」→ SUG1000000YE「TV 通用查询组」（195 人）。
--   CK1072（SUR1000004LY）不在该用户组 → 从未看见过 STSQ；且 SKRP 的入口疑似被顶掉。
--
-- 本脚本两段，单事务：
--   段1 恢复：SMU1000005FX 改回 SPI10000034M / MenuSequence='03'，AccessList 原值不动（保留密文）。
--   段2 挂载：STSQ 新增一行到 SMG100000228「Q.WMS查询」（SUG1000001YN SMT备料组，13 人，CK1072 在组内）。
--
-- 段1 用直接 UPDATE 而非 SysMenuSaveData：SysMenuSaveData 的"更新分支"语义本轮未核实，
--   且 AccessList 需要原样保留密文，不便走明文入参。此处属已声明的偏差，复审时重点看。
-- 段2 走标准过程 dbo.SysMenuSaveData（@AccessList 收明文、过程内部加密）。
--
-- 幂等：两段都可重复执行；已处于目标状态时跳过并打印。
-- 判据：末尾 SELECT 返回 2 行 —— 恢复后的 SKRP 行 + 新挂的 STSQ 行。
-- 回滚：见 rollback_fix_stsq.sql
-- ====================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @PluginStsq  CHAR(12) = 'SPI10000034K',
        @PluginSkrp  CHAR(12) = 'SPI10000034M',
        @BrokenMenu CHAR(12) = 'SMU1000005FX',
        @BrokenGroup CHAR(12) = 'SUU10000023Q',
        @MenuGroupTarget CHAR(12) = 'SMG100000228',
        @UserGroupTarget CHAR(12) = 'SUG1000001YN',
        @UserTarget CHAR(12) = 'SUR1000004LY',
        @SeqTarget CHAR(2) = '12';

BEGIN TRY
    BEGIN TRANSACTION;

    -- 1) 目标库校验
    IF DB_NAME() <> N'OrBitXIZC'
    BEGIN
        RAISERROR(N'当前库不是 OrBitXIZC，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 2) 插件校验：STSQ 与 SKRP 都要在，且命令对应
    IF NOT EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH (UPDLOCK, HOLDLOCK)
                   WHERE PluginId = @PluginStsq AND RTRIM(PluginCommand) = N'STSQ')
    BEGIN
        RAISERROR(N'插件 SPI10000034K（STSQ）不存在或命令不符，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;
    IF NOT EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH (UPDLOCK, HOLDLOCK)
                   WHERE PluginId = @PluginSkrp AND RTRIM(PluginCommand) = N'SKRP')
    BEGIN
        RAISERROR(N'插件 SPI10000034M（SKRP）不存在或命令不符，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 3) 成员校验：CK1072 必须在目标用户组内
    IF NOT EXISTS (SELECT 1 FROM dbo.SysUser_UserGroup WITH (UPDLOCK, HOLDLOCK)
                   WHERE UserId = @UserTarget AND UserGroupId = @UserGroupTarget)
    BEGIN
        RAISERROR(N'CK1072（SUR1000004LY）已不在 SUG1000001YN 组内，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 4) 菜单组归属校验
    IF NOT EXISTS (SELECT 1 FROM dbo.SysMenuGroup WITH (UPDLOCK, HOLDLOCK)
                   WHERE MenuGroupId = @MenuGroupTarget AND UserGroupId = @UserGroupTarget)
    BEGIN
        RAISERROR(N'菜单组 SMG100000228 归属用户组不是 SUG1000001YN，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- ================= 段1：恢复被顶掉的 SKRP 行 =================
    IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
               WHERE MenuId = @BrokenMenu AND PlugInId = @PluginStsq)
    BEGIN
        -- 恢复前：该组内序号 03 不能被本行以外的行占用
        IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
                   WHERE MenuGroupId = @BrokenGroup AND MenuSequence = '03'
                     AND MenuId <> @BrokenMenu)
        BEGIN
            RAISERROR(N'B.Inquiry 组内序号 03 已被其它行占用，无法原样恢复，需人工确认', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END;

        UPDATE dbo.SysMenu
        SET    PlugInId     = @PluginSkrp,
               MenuSequence = '03'
        WHERE  MenuId       = @BrokenMenu
          AND  PlugInId     = @PluginStsq;

        IF @@ROWCOUNT <> 1
        BEGIN
            RAISERROR(N'恢复 SKRP 菜单行影响行数 <> 1，回滚', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END;
        PRINT N'>> 已恢复 SKRP 菜单行 SMU1000005FX（PlugInId=SPI10000034M, MenuSequence=03）';
    END
    ELSE
    BEGIN
        PRINT N'>> SMU1000005FX 已不指向 STSQ，跳过恢复段';
    END;

    -- ================= 段2：把 STSQ 正确挂到 Q.WMS查询 =================

    -- 5) 序号校验：'12' 不能已被本组其它行占用
    IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
               WHERE MenuGroupId = @MenuGroupTarget AND MenuSequence = @SeqTarget
                 AND PlugInId <> @PluginStsq)
    BEGIN
        RAISERROR(N'菜单组 SMG100000228 内序号 12 已被占用，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 6) 幂等：目标组下已有 STSQ 行时，必须与预期完全一致
    IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
               WHERE PlugInId = @PluginStsq AND MenuGroupId = @MenuGroupTarget)
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
                   WHERE PlugInId = @PluginStsq AND MenuGroupId = @MenuGroupTarget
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
         @I_ParentPKId         = @MenuGroupTarget,
         @I_Parameter          = N'',
         @PlugInId             = @PluginStsq,
         @MenuSequence         = @SeqTarget,
         @AccessList           = N'(0)',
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
                     AND PlugInId = @PluginStsq AND MenuSequence = @SeqTarget
                     AND dbo.fn_DecryptString(AccessList) = N'(0)')
    BEGIN
        RAISERROR(N'写入后校验不通过，回滚', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    IF (SELECT COUNT(*) FROM dbo.SysMenu
        WHERE PlugInId = @PluginStsq AND MenuGroupId = @MenuGroupTarget) <> 1
    BEGIN
        RAISERROR(N'该组下 STSQ 菜单行不唯一，回滚', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    COMMIT TRANSACTION;
    PRINT N'>> 已挂 STSQ 到「Q.WMS查询」，MenuId=' + @mid + N'（回滚请用 rollback_fix_stsq.sql）';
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
WHERE  (m.PlugInId = @PluginStsq AND m.MenuGroupId = @MenuGroupTarget)
   OR    m.MenuId = @BrokenMenu;
