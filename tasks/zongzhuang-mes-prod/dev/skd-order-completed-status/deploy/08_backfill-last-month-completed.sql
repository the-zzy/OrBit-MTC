-- =====================================================================
-- 总装 SKD11：回写最近一个月满足「已完成」条件的订单状态和完成时间
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.SKDOrderInfo.MainState / CompleteTime
--
-- 口径：
--   - 最近一个月创建（CreateTime >= DATEADD(month,-1,GETDATE())）
--   - 非 508 开头的明细全部「已包装数量 = 元件总数」，有明细且 TotalQty > 0
--   - 当前 MainState 不是 '7' 的才更新
--   - CompleteTime 取该订单最后一条未取消 KDBoxItem.CreateDate（无则 GETDATE()）
-- 2026-12-15 预检：2 条（SKDM00000VFK、SKDM00000VFL）
-- 回滚：rollback/08_backfill-last-month-completed.rollback.sql
-- =====================================================================
SET NOCOUNT ON;

;WITH Ord AS (
    SELECT  SKDOrderInfoId, OrderNo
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
),
LastBox AS (
    SELECT  k.OrderName, MAX(bi.CreateDate) AS CompleteTime
    FROM    dbo.KDOrderInfo k WITH (NOLOCK)
    JOIN    Ord o ON o.OrderNo = k.OrderName
    JOIN    dbo.KDBoxItem bi WITH (NOLOCK)
            ON bi.KDOrderInfoId = k.KDOrderInfoId AND bi.IsCancel = 0
    GROUP BY k.OrderName
)
UPDATE  o
SET     o.MainState = '7',
        o.CompleteTime = ISNULL(lb.CompleteTime, GETDATE())
FROM    dbo.SKDOrderInfo o
JOIN    Ord ord ON ord.SKDOrderInfoId = o.SKDOrderInfoId
JOIN    Stat s ON s.SKDOrderInfoId = o.SKDOrderInfoId
LEFT JOIN LastBox lb ON lb.OrderName = o.OrderNo
WHERE   s.ItemCnt > 0
  AND   s.TotalQty > 0
  AND   s.BadCnt = 0
  AND   ISNULL(o.MainState, '') <> '7';
