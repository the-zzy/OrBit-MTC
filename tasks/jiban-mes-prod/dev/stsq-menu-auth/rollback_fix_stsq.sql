-- ====================================================
-- 回滚 fix_stsq_menu.sql：删除本次挂到 Q.WMS查询 的 STSQ 行，并把 SMU1000005FX 改回 SKRP
-- ====================================================
-- 目标库：基板正式 jiban-mes-prod（172.16.9.111 / OrBitXIZC）
-- 执行顺序：先跑 fix_stsq_menu.sql 并记录末尾 SELECT 返回的 STSQ 新行 MenuId，
--           把 @MenuIdStsq 填成该值后再执行本脚本。
--
-- 行为：
--   1) 删除 MenuId = @MenuIdStsq 的那一行（必须恰好 1 行，否则报错回滚）
--   2) 把 SMU1000005FX 的 PlugInId 改回 SPI10000034M（SKRP）、MenuSequence 改回 '03'
--      —— 回滚到 12-05 那次误改之前的状态
--
-- 注意：第 2 步把菜单行退回 12-05 之前的 SKRP 指向，即"SKRP 有入口、STSQ 没有入口"，
--       这是变更前的原始状态；CK1072 的 STSQ 权限随第 1 步一并收回。
-- ====================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @MenuIdStsq CHAR(12) = '<<填 fix_stsq_menu.sql 返回的 STSQ 新行 MenuId>>',
        @PluginStsq CHAR(12) = 'SPI10000034K',
        @PluginSkrp CHAR(12) = 'SPI10000034M',
        @BrokenMenu CHAR(12) = 'SMU1000005FX';

BEGIN TRY
    BEGIN TRANSACTION;

    IF DB_NAME() <> N'OrBitXIZC'
    BEGIN
        RAISERROR(N'当前库不是 OrBitXIZC，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- 1) 删除本次新增的 STSQ 行，必须恰好 1 行
    DECLARE @cnt INT = (SELECT COUNT(*) FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
                        WHERE MenuId = @MenuIdStsq AND PlugInId = @PluginStsq);
    IF @cnt <> 1
    BEGIN
        RAISERROR(N'目标 STSQ 菜单行不存在或不唯一（行数=%d），请核对 @MenuIdStsq', 16, 1, @cnt);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    DELETE FROM dbo.SysMenu WHERE MenuId = @MenuIdStsq AND PlugInId = @PluginStsq;
    IF @@ROWCOUNT <> 1
    BEGIN
        RAISERROR(N'删除 STSQ 菜单行影响行数 <> 1，回滚', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;
    PRINT N'>> 已删除 STSQ 菜单行 ' + @MenuIdStsq;

    -- 2) 恢复 SKRP 指向
    IF EXISTS (SELECT 1 FROM dbo.SysMenu WITH (UPDLOCK, HOLDLOCK)
               WHERE MenuId = @BrokenMenu AND PlugInId = @PluginStsq)
    BEGIN
        UPDATE dbo.SysMenu
        SET    PlugInId     = @PluginSkrp,
               MenuSequence = '03'
        WHERE  MenuId       = @BrokenMenu
          AND  PlugInId     = @PluginStsq;
        PRINT N'>> 已把 SMU1000005FX 改回 SKRP';
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT m.MenuId, m.MenuGroupId, m.PlugInId, p.PluginCommand, p.PluginName, m.MenuSequence,
       dbo.fn_DecryptString(m.AccessList) AS AccessPlain
FROM   dbo.SysMenu m
LEFT JOIN dbo.SysPlugIn p ON p.PluginId = m.PlugInId
WHERE  m.MenuId = @BrokenMenu;
