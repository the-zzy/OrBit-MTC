-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：月份提示文案改回「月份」（值列表已给出格式，不用再写「格式 2026-12」）
-- 说明：SysTextSaveModuleValue 已有行时不覆盖 Text2，2026-12-14 截图里标签仍是旧文案，这里直接 UPDATE。
-- 幂等：可重跑
-- =============================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

UPDATE dbo.SysText
SET    Text2 = N'月份'
WHERE  TextOwner = N'[Public Text]'
  AND  TextModule = N'DutyMonth'
  AND  ISNULL(Text2, N'') <> N'月份';

PRINT N'>> 月份提示文案已改为「月份」';

GO
