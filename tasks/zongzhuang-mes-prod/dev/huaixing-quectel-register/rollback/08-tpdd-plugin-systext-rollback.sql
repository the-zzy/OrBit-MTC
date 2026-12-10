-- =====================================================================
-- 需求10 · 08 回滚：删除本次补的 TPDD 插件多语言行
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：TextOwner + TextModule 精确匹配（本批之前该插件没有这一行）。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.SysText
WHERE RTRIM(TextOwner) = '[Public Text]'
  AND RTRIM(TextModule) = 'SPI10000035E';
