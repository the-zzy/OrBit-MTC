-- =====================================================================
-- 总装 SKD11：把最近一个月的「已完成」订单状态更新为 7
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.SKDOrderInfo.MainState（一次性数据更新）
--
-- 口径（用户 2026-12-15 确认）：
--   - 范围：最近一个月创建的订单（CreateTime >= DATEADD(month,-1,GETDATE())）
--   - 包括 MainState 为空的订单
--   - 排除虚拟物料：SKDOrderItem.MtcPartNo 以 508 开头的不参与判断
--   - 完成条件：所有非虚拟物料的「已包装数量」=「元件总数」
--     （已包装数量 = SKDOrderItemTreeView 同口径：KDOrderItem + KDBoxItem + KDBoxInfo，
--      过滤 IsCancel=0 / IsGift='否'）
--   - 无明细或 TotalQty=0 的订单不标记
--   - MainState 置为 '7'（新增状态「已完成」）
-- 幂等：已为 '7' 的不会再更新。
-- 回滚：rollback/02_update-order-status-completed.rollback.sql（按主键恢复原值）
-- =====================================================================
SET NOCOUNT ON;

WITH Ord AS (
    SELECT  SKDOrderInfoId, MainState
    FROM    dbo.SKDOrderInfo WITH (NOLOCK)
    WHERE   CreateTime >= DATEADD(month, -1, GETDATE())
      AND   ISNULL(MainState, '') <> '7'
),
Items AS (
    SELECT  i.SKDOrderInfoId, i.TotalQty, ISNULL(p.RealQty, 0) AS RealQty
    FROM    dbo.SKDOrderItem i WITH (NOLOCK)
    JOIN    Ord o ON o.SKDOrderInfoId = i.SKDOrderInfoId
    OUTER APPLY (
        SELECT  SUM(c.RealQty) AS RealQty
        FROM    dbo.KDOrderItem b WITH (NOLOCK)
        JOIN    dbo.KDBoxItem c WITH (NOLOCK) ON c.KDOrderItemId = b.KDOrderItemId
        JOIN    dbo.KDBoxInfo d WITH (NOLOCK) ON d.KDBoxInfoId = c.KDBoxInfoId
        WHERE   b.SKDOrderItemId = i.SKDOrderItemId
          AND   c.IsCancel = 0
          AND   c.IsGift = N'否'
          AND   b.IsCancel = 0
          AND   d.IsCancel = 0
    ) p
    WHERE   ISNULL(LTRIM(RTRIM(i.MtcPartNo)), '') NOT LIKE '508%'
),
Stat AS (
    SELECT  SKDOrderInfoId,
            COUNT(*) AS ItemCnt,
            SUM(ISNULL(TotalQty, 0)) AS TotalQty,
            SUM(CASE WHEN RealQty <> ISNULL(TotalQty, 0) THEN 1 ELSE 0 END) AS BadCnt
    FROM    Items
    GROUP BY SKDOrderInfoId
)
UPDATE  o
SET     o.MainState = '7'
FROM    dbo.SKDOrderInfo o
JOIN    Ord ord ON ord.SKDOrderInfoId = o.SKDOrderInfoId
JOIN    Stat s ON s.SKDOrderInfoId = o.SKDOrderInfoId
WHERE   s.ItemCnt > 0
  AND   s.TotalQty > 0
  AND   s.BadCnt = 0;
