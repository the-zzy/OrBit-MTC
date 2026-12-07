-- ====================================================
-- 回退：移除 STSQ 在「Q.WMS查询」菜单组下的菜单行
-- ====================================================
-- 目标库：基板正式 jiban-mes-prod
-- 对应：add_menu_stsq.sql
--
-- ⚠ 按发布记录的 MenuId 精确删行，不再按 (PlugInId, MenuGroupId) 匹配，
--   避免误伤同组同插件的其它行；DELETE 目标表不带 NOLOCK（SQL Server 不支持）。
-- ⚠ 若发布时脚本走了「已存在且符合预期→跳过」分支，则没有新增行，
--   不要用本脚本按组+插件去删；应先把发布记录的 MenuId 填进来再执行。
--
-- 用法：把 @MenuIdTarget 改成发布记录里的 MenuId（例如 SMU10000xxxx），再执行。
-- 判据：末尾 SELECT 应返回 0 行；删除行数必须是 1（0 说明本来就没有，>1 说明条件放宽了，需人工查）。
-- ====================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @PluginIdTarget CHAR(12) = 'SPI10000034K',
        @MenuGroupTarget CHAR(12) = 'SMG100000228',
        @MenuIdTarget CHAR(12) = N'';   -- ← 填发布记录的 MenuId；空值直接中止

BEGIN TRY
    BEGIN TRANSACTION;

    IF DB_NAME() <> N'OrBitXIZC'
    BEGIN
        RAISERROR(N'当前库不是 OrBitXIZC，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    IF @MenuIdTarget IS NULL OR LTRIM(@MenuIdTarget) = ''
    BEGIN
        RAISERROR(N'未填 @MenuIdTarget，拒绝按组+插件批量删除，中止', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    DELETE FROM dbo.SysMenu
    WHERE MenuId = @MenuIdTarget
      AND PlugInId = @PluginIdTarget
      AND MenuGroupId = @MenuGroupTarget;

    IF @@ROWCOUNT <> 1
    BEGIN
        RAISERROR(N'删除行数=%d，不是 1 行，回滚', 16, 1, @@ROWCOUNT);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    COMMIT TRANSACTION;
    PRINT N'>> 已回退 MenuId=' + @MenuIdTarget;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT COUNT(*) AS RemainingRows
FROM dbo.SysMenu
WHERE PlugInId = @PluginIdTarget AND MenuGroupId = @MenuGroupTarget;
