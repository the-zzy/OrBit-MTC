-- ============================================================
-- 02 Get 批号命中率（哪些批号查不到 / 是不是扫码错）
-- 库：jiban-mes-prod    只读    单条 SELECT，可直接走 MCP query
-- 口径：取当天 Get 报文里的锡膏批号，逐个查两张表是否存在。
--       · WW_RMInventory              = 现网过程的存在性校验表
--       · VendorDeliveryItemLot       = 现网过程的取数表
--       两表都命中 → 正常；只有一张命中 → 现网会返回「成功 + 空结果集」（缺陷）
--       两表都没有 → 报「锡膏条码不存在」，多半是设备扫码错
-- 判读：
--   · InRM=0 AND InVendorDelivery=0 的批号，单独捞出来给现场核对
--     已知样本：RAFYX0300001038201（多尾字符1）、RSZFPY00200000010681（多尾字符1）、
--               RGFM3000000005809（J 误识为 3，真值 RGFMJ000000005809）
--   · 同一批号短时间重复多次 → 设备在重试，说明没拿到想要的结果
-- ============================================================
WITH P AS (
    SELECT 3221060 AS StartID,          -- <<当天起始ID，見 00>>
           3242388 AS EndID,            -- <<当天结束ID，見 00>>
           CAST('2026-12-11' AS date) AS Day
),
R AS (
    SELECT x.ID,
           x.CreateDate,
           COALESCE(JSON_VALUE(x.xmlcol, '$.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.LotSN'),
                    JSON_VALUE(x.xmlcol, '$.data.sn')) AS LotSN
    FROM dbo.xml_tmp x
    JOIN P ON x.ID >= P.StartID AND x.ID < P.EndID
    WHERE x.TriggerProcedure = 'API_GetSolderData'
      AND CAST(x.CreateDate AS date) = P.Day
),
S AS (SELECT DISTINCT LotSN FROM R WHERE LotSN IS NOT NULL AND LotSN <> ''),
RM AS (
    SELECT s.LotSN, COUNT(*) AS Cnt
    FROM dbo.WW_RMInventory w
    JOIN S s ON w.LotSN = s.LotSN
    GROUP BY s.LotSN
),
VD AS (
    SELECT s.LotSN, COUNT(*) AS Cnt
    FROM dbo.VendorDeliveryItemLot v
    JOIN S s ON v.LotSN = s.LotSN
    GROUP BY s.LotSN
)
SELECT r.LotSN,
       ISNULL(rm.Cnt, 0)                                        AS InRM,
       ISNULL(vd.Cnt, 0)                                        AS InVendorDelivery,
       CASE WHEN ISNULL(rm.Cnt, 0) > 0 AND ISNULL(vd.Cnt, 0) > 0 THEN N'两表都有·正常'
            WHEN ISNULL(rm.Cnt, 0) > 0 THEN N'只在库存表·会返回成功但空结果集'
            WHEN ISNULL(vd.Cnt, 0) > 0 THEN N'只在送货表·会被误判不存在'
            ELSE N'两表都无·扫码错或未入库' END                 AS Judge,
       COUNT(*)                                                 AS ReqCnt,
       MIN(r.CreateDate)                                        AS FirstTime,
       MAX(r.CreateDate)                                        AS LastTime,
       DATEDIFF(SECOND, MIN(r.CreateDate), MAX(r.CreateDate))   AS SpanSec
FROM R r
LEFT JOIN RM rm ON rm.LotSN = r.LotSN
LEFT JOIN VD vd ON vd.LotSN = r.LotSN
GROUP BY r.LotSN, ISNULL(rm.Cnt, 0), ISNULL(vd.Cnt, 0)
ORDER BY ReqCnt DESC, r.LotSN;
