-- ============================================================
-- 04 幂等重复检测
-- 库：jiban-mes-prod    只读
-- 状态：⬜ 待新表落地后启用（事件表 / 响应留痕表）
-- 口径：幂等键建议 = action + sn + requestTime。
--       同一键出现多次 = 设备重传；正确实现应「首次落库、后续忽略」。
-- 判读：
--   · DupReqCnt > 0 且 DupEventCnt = 0 → 幂等生效（重复报文被拦住）
--   · DupReqCnt > 0 且 DupEventCnt > 0 → 幂等失效，重复落库了
--   · ReqTimeZero 占比高 → 设备没传时间戳，幂等键退化成 action+sn，
--     同一瓶一天内多次同动作会被误判成重复，要另加窗口
-- 已知：设备侧 requestTime 有时传 0（2026-10-12 那批里就有）
-- ============================================================
WITH P AS (
    SELECT 3221060 AS StartID,          -- <<当天起始ID，見 00>>
           3242388 AS EndID,
           CAST('2026-12-11' AS date) AS Day
),
REQ AS (
    SELECT JSON_VALUE(x.xmlcol, '$.action')      AS Action,
           JSON_VALUE(x.xmlcol, '$.data.sn')     AS Sn,
           ISNULL(NULLIF(JSON_VALUE(x.xmlcol, '$.requestTime'), ''), '0') AS ReqTime,
           COUNT(*)                              AS ReqCnt
    FROM dbo.xml_tmp x
    JOIN P ON x.ID >= P.StartID AND x.ID < P.EndID
    WHERE x.TriggerProcedure = 'API_UploadSolderData'
      AND CAST(x.CreateDate AS date) = P.Day
    GROUP BY JSON_VALUE(x.xmlcol, '$.action'),
             JSON_VALUE(x.xmlcol, '$.data.sn'),
             ISNULL(NULLIF(JSON_VALUE(x.xmlcol, '$.requestTime'), ''), '0')
),
-- ⬜ 待新表：设备事件表（已落库的行）
EVT AS (
    SELECT e.Action, e.Sn, ISNULL(e.ReqTime, '0') AS ReqTime, COUNT(*) AS EventCnt
    FROM dbo.SolderDeviceEvent e          -- <<表名待定>>
    WHERE CAST(e.CreateDate AS date) = (SELECT Day FROM P)
    GROUP BY e.Action, e.Sn, ISNULL(e.ReqTime, '0')
)
SELECT r.Action,
       r.Sn,
       r.ReqTime,
       r.ReqCnt                                              AS ReqCnt,
       ISNULL(e.EventCnt, 0)                                 AS EventCnt,
       CASE WHEN r.ReqCnt > 1 THEN r.ReqCnt - 1 ELSE 0 END   AS DupReqCnt,
       CASE WHEN ISNULL(e.EventCnt, 0) > 1 THEN e.EventCnt - 1 ELSE 0 END AS DupEventCnt,
       CASE WHEN r.ReqTime = '0' THEN N'无时间戳·幂等键退化'
            WHEN r.ReqCnt > 1 AND ISNULL(e.EventCnt, 0) <= 1 THEN N'幂等生效'
            WHEN r.ReqCnt > 1 AND ISNULL(e.EventCnt, 0) > 1  THEN N'幂等失效·重复落库'
            ELSE N'正常' END                                 AS Judge
FROM REQ r
LEFT JOIN EVT e ON e.Action = r.Action AND e.Sn = r.Sn AND e.ReqTime = r.ReqTime
ORDER BY DupReqCnt DESC, r.Action, r.Sn;
