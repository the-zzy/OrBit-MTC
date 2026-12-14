-- ============================================================
-- 03 Upload 落库核对（报文数 vs 事件表 vs 业务表）
-- 库：jiban-mes-prod    只读
-- 状态：⬜ 待新表落地后启用 —— 表名 SolderDeviceEvent 为方案 A 的建议名，
--       实际落地叫什么就改这里；方案 B（API 直写 Accessory*）则删掉 EventCnt 段
-- 口径：一条设备事件报文 = 事件表一行 = 业务表一行。
--       三者差值必须为 0；不为 0 就是丢事件或重复落库。
-- 判读：
--   · ReqCnt > EventCnt      → 有报文没落库（解析失败 / 校验拦下 / 过程报错）
--   · EventCnt > BizCnt      → 事件进了事件表但没转写进业务表（方案 A 的转写层漏了）
--   · BizCnt > EventCnt      → 重复落库，幂等失效
--   · UnmatchedSn 非空       → 设备报的条码在系统里根本不存在，单独给现场
-- ============================================================
WITH P AS (
    SELECT 3221060 AS StartID,          -- <<当天起始ID，見 00>>
           3242388 AS EndID,
           CAST('2026-12-11' AS date) AS Day
),
REQ AS (
    SELECT JSON_VALUE(x.xmlcol, '$.action')        AS Action,
           JSON_VALUE(x.xmlcol, '$.data.sn')       AS Sn,
           JSON_VALUE(x.xmlcol, '$.requestTime')   AS ReqTime,
           COUNT(*)                                AS ReqCnt
    FROM dbo.xml_tmp x
    JOIN P ON x.ID >= P.StartID AND x.ID < P.EndID
    WHERE x.TriggerProcedure = 'API_UploadSolderData'
      AND CAST(x.CreateDate AS date) = P.Day
    GROUP BY JSON_VALUE(x.xmlcol, '$.action'),
             JSON_VALUE(x.xmlcol, '$.data.sn'),
             JSON_VALUE(x.xmlcol, '$.requestTime')
),
-- ⬜ 待新表：设备事件表（方案 A）
EVT AS (
    SELECT e.Action, e.Sn, COUNT(*) AS EventCnt
    FROM dbo.SolderDeviceEvent e          -- <<表名待定>>
    WHERE CAST(e.CreateDate AS date) = (SELECT Day FROM P)
    GROUP BY e.Action, e.Sn
),
-- 业务表按 action 映射（现网三张表）
BIZ AS (
    SELECT N'FreezerSolder'   AS Action, i.AccessoryBarcodeScan AS Sn, COUNT(*) AS BizCnt
    FROM dbo.AccessoryInRefrigerator i
    WHERE i.IsCancel = 0 AND CAST(i.CreateDate AS date) = (SELECT Day FROM P)
    GROUP BY i.AccessoryBarcodeScan
    UNION ALL
    SELECT N'DefrosterSolder', o.AccessoryBarcodeScan, COUNT(*)
    FROM dbo.AccessoryOutRefrigerator o
    WHERE o.IsCancel = 0 AND CAST(o.CreateDate AS date) = (SELECT Day FROM P)
    GROUP BY o.AccessoryBarcodeScan
    UNION ALL
    SELECT N'MixerSolder', s.AccessoryBarcodeScan, COUNT(*)
    FROM dbo.AccessoryStir s
    WHERE s.IsCancel = 0 AND CAST(s.CreateDate AS date) = (SELECT Day FROM P)
    GROUP BY s.AccessoryBarcodeScan
)
SELECT ISNULL(r.Action, e.Action)                       AS Action,
       ISNULL(r.Sn, e.Sn)                               AS Sn,
       ISNULL(r.ReqCnt, 0)                              AS ReqCnt,
       ISNULL(e.EventCnt, 0)                            AS EventCnt,
       ISNULL(b.BizCnt, 0)                              AS BizCnt,
       ISNULL(r.ReqCnt, 0) - ISNULL(e.EventCnt, 0)      AS LostAtParse,
       ISNULL(e.EventCnt, 0) - ISNULL(b.BizCnt, 0)      AS LostAtTranscribe,
       CASE WHEN ISNULL(r.ReqCnt, 0) = ISNULL(e.EventCnt, 0)
             AND ISNULL(e.EventCnt, 0) = ISNULL(b.BizCnt, 0) THEN N'OK'
            ELSE N'不一致·查' END                       AS Judge
FROM REQ r
FULL JOIN EVT e ON e.Action = r.Action AND e.Sn = r.Sn
LEFT JOIN BIZ b ON b.Action = ISNULL(r.Action, e.Action) AND b.Sn = ISNULL(r.Sn, e.Sn)
ORDER BY Judge DESC, Action, Sn;
