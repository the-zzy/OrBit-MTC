-- =====================================================================
-- 总装 SKD11：回填已完成订单的订单完成时间
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.SKDOrderInfo.CompleteTime
--
-- 口径：MainState='7' 且 CompleteTime IS NULL 的订单，取该订单最后一条 KDBoxItem
--       （IsCancel=0）的 CreateDate 作为完成时间；2026-12-15 预检 227 条均有值。
-- 幂等：CompleteTime 已有值的不再更新。
-- 回滚：rollback/07_backfill-SKDOrderInfo-CompleteTime.rollback.sql
-- =====================================================================
SET NOCOUNT ON;

;WITH LastBox AS (
    SELECT  k.OrderName, MAX(bi.CreateDate) AS CompleteTime
    FROM    dbo.KDOrderInfo k WITH (NOLOCK)
    JOIN    dbo.SKDOrderInfo o WITH (NOLOCK) ON o.OrderNo = k.OrderName
    JOIN    dbo.KDBoxItem bi WITH (NOLOCK)
            ON bi.KDOrderInfoId = k.KDOrderInfoId AND bi.IsCancel = 0
    WHERE   o.MainState = '7'
      AND   o.CompleteTime IS NULL
    GROUP BY k.OrderName
)
UPDATE  o
SET     o.CompleteTime = lb.CompleteTime
FROM    dbo.SKDOrderInfo o
JOIN    LastBox lb ON lb.OrderName = o.OrderNo
WHERE   o.MainState = '7'
  AND   o.CompleteTime IS NULL;
