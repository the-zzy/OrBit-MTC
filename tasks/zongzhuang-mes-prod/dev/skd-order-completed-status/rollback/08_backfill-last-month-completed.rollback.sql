-- =====================================================================
-- 回滚：恢复 08 回写的 2 条最近一个月订单状态和完成时间
-- =====================================================================
SET NOCOUNT ON;

;WITH Pre AS (
    SELECT * FROM (VALUES
        ('SKDM00000VFK', '',   NULL),
        ('SKDM00000VFL', '1',  NULL)
    ) v(SKDOrderInfoId, MainState, CompleteTime)
)
UPDATE  o
SET     o.MainState = p.MainState,
        o.CompleteTime = p.CompleteTime
FROM    dbo.SKDOrderInfo o
JOIN    Pre p ON p.SKDOrderInfoId = o.SKDOrderInfoId
WHERE   o.MainState = '7';
