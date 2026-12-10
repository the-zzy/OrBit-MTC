-- =====================================================================
-- 需求10 · 09 回滚：把 TPDD 菜单从「O.Engineer」菜单组移除
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：MenuGroupId + PlugInId 精确匹配（本批之前该组下没有 TPDD）。
-- 不影响 TPDD 在「A.Quality」「MES出货箱单」两个菜单组里的既有挂载。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.SysMenu
WHERE RTRIM(MenuGroupId) = 'SMG1000000WU'
  AND RTRIM(PlugInId)    = 'SPI10000035E';
