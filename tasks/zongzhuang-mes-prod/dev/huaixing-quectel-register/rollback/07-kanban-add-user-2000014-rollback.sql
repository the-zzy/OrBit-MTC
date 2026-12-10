-- =====================================================================
-- 需求10 · 07 回滚：把用户 2000014（邹伟文 / SUR1000005GT）从 1号楼温湿度看板移除
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：KanbanId + UserId 精确匹配（该用户在本批之前不在任何看板里）。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.Kanban_User
WHERE RTRIM(KanbanId) = 'KBN1000000Y3'
  AND RTRIM(UserId)   = 'SUR1000005GT';
