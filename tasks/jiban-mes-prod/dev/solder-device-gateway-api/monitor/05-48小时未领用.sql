-- ============================================================
-- 05 锡膏出冰箱超 48 小时未领用
-- 库：jiban-mes-prod    只读    现在就能跑（不依赖新表）
-- 口径：与现有 OA 推送过程 AccessoryTimeOutSendMsgToOADoMethod 完全一致：
--       DATEDIFF(MINUTE, AccessoryOutRefrigerator.CreateDate, GETDATE()) > 2880
--       AND IsUsed = 0 AND IsCancel = 0
--       2880 分钟 = 48 小时
-- ⚠️ 待业务确认（需求12 阶段 0 第 5 条）：
--   · 计时起点是「出冰箱」还是「二次入冰箱之后」？本 SQL 按出冰箱算，与现有推送一致。
--     若改成二次入冰箱，起点要换成该条码第二条有效 AccessoryInRefrigerator.CreateDate。
--   · 现有推送排除了特例条码 RAFWTO0000001492，本 SQL 未排除（ExcludeFlag 标出来）。
-- 判读：
--   · 本 SQL 条数应与当天 OA 推送条数对得上（推送按 TypeCodeId='TPCX0000000M' 维护的人）
--   · OverHours 越大越该处理；ExcludeFlag=1 的看业务要不要一起排除
-- ============================================================
SELECT TOP 200
       a.AccessoryBarcodeScan                                       AS LotSN,
       pr.prdname                                                   AS ProductName,
       a.CreateDate                                                 AS OutRefrigeratorTime,
       DATEDIFF(MINUTE, a.CreateDate, GETDATE())                    AS OverMinutes,
       DATEDIFF(HOUR,   a.CreateDate, GETDATE())                    AS OverHours,
       CASE WHEN a.AccessoryBarcodeScan = 'RAFWTO0000001492'
            THEN N'现有推送已排除' ELSE N'' END                     AS ExcludeFlag
FROM dbo.AccessoryOutRefrigerator a
LEFT JOIN dbo.Product pr ON pr.ProductId = a.ProductId
WHERE a.IsCancel = 0
  AND a.IsUsed = 0
  AND DATEDIFF(MINUTE, a.CreateDate, GETDATE()) > 2880
ORDER BY a.CreateDate;

-- 附：按品号汇总，看是哪种锡膏最容易积压
/*
SELECT pr.prdname AS ProductName,
       COUNT(*)   AS Cnt,
       MAX(DATEDIFF(HOUR, a.CreateDate, GETDATE())) AS MaxOverHours
FROM dbo.AccessoryOutRefrigerator a
LEFT JOIN dbo.Product pr ON pr.ProductId = a.ProductId
WHERE a.IsCancel = 0
  AND a.IsUsed = 0
  AND DATEDIFF(MINUTE, a.CreateDate, GETDATE()) > 2880
GROUP BY pr.prdname
ORDER BY Cnt DESC;
*/
