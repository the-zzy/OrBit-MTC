-- ============================================================
-- 06 锡膏冰箱温湿度完整性（半小时一条）
-- 库：jiban-mes-prod    只读
-- 状态：⬜ 待新表落地后启用 —— 库里现在没有锡膏冰箱专用温湿度表。
--       现有 TemperatureDevice / TemperatureDeviceData（34.1 万行）是
--       厂区环境维度（怀兴/移远那条线），不是锡膏冰箱，不要混用。
-- 口径：按设备 + 时段核对是否每 30 分钟有一条。
-- 判读：
--   · ExpectedCnt = 当天已过的半小时格数；ActualCnt 少多少就是缺报多少格
--   · MaxGapMin 远大于 30 → 断网/设备掉线，把缺报时段列给供应商
--   · 台账里有设备但一整天 0 条 → 设备没接上或没启用
--   · 数值列注意哨兵：现有温湿度表用 -999 表示无效值，统计时必须排除，
--     且温度和湿度要各自排除（只过滤温度会出「湿度 -999%」）
-- ============================================================
WITH P AS (
    SELECT CAST('2026-12-11' AS date) AS Day
),
-- ⬜ 待新表：冰箱台账 + 采集数据
DEV AS (
    SELECT d.DeviceId, d.DeviceName, d.Location
    FROM dbo.SolderFridgeDevice d          -- <<表名待定>>
),
DAT AS (
    SELECT t.DeviceId, t.CollectTime, t.Temperature, t.Humidity
    FROM dbo.SolderFridgeTempData t        -- <<表名待定>>
    WHERE CAST(t.CollectTime AS date) = (SELECT Day FROM P)
)
SELECT dv.DeviceName,
       dv.Location,
       COUNT(da.CollectTime)                                          AS ActualCnt,
       DATEDIFF(MINUTE, CAST(P.Day AS datetime), GETDATE()) / 30      AS ExpectedCnt,
       COUNT(da.CollectTime)
         - DATEDIFF(MINUTE, CAST(P.Day AS datetime), GETDATE()) / 30   AS DiffCnt,
       SUM(CASE WHEN da.Temperature <= -900 OR da.Temperature IS NULL
                THEN 1 ELSE 0 END)                                     AS BadTemp,
       SUM(CASE WHEN da.Humidity <= -900 OR da.Humidity IS NULL
                THEN 1 ELSE 0 END)                                     AS BadHumidity,
       MIN(da.CollectTime)                                             AS FirstTime,
       MAX(da.CollectTime)                                             AS LastTime
FROM DEV dv
CROSS JOIN P
LEFT JOIN DAT da ON da.DeviceId = dv.DeviceId
GROUP BY dv.DeviceName, dv.Location, P.Day
ORDER BY DiffCnt, dv.DeviceName;

-- 附：缺报时段明细（按 30 分钟分格，看哪几格是空的）
/*
WITH P AS (SELECT CAST('2026-12-11' AS date) AS Day),
SLOT AS (
    SELECT DATEADD(MINUTE, 30 * n, CAST(P.Day AS datetime)) AS SlotTime
    FROM P
    CROSS JOIN (SELECT TOP 48 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
                FROM sys.all_objects) n
    WHERE DATEADD(MINUTE, 30 * n, CAST(P.Day AS datetime)) <= GETDATE()
),
DAT AS (
    SELECT t.DeviceId, t.CollectTime
    FROM dbo.SolderFridgeTempData t
    WHERE CAST(t.CollectTime AS date) = (SELECT Day FROM P)
)
SELECT dv.DeviceName, s.SlotTime, N'缺报' AS Status
FROM dbo.SolderFridgeDevice dv
CROSS JOIN SLOT s
LEFT JOIN DAT da ON da.DeviceId = dv.DeviceId
                AND da.CollectTime >= s.SlotTime
                AND da.CollectTime <  DATEADD(MINUTE, 30, s.SlotTime)
WHERE da.CollectTime IS NULL
ORDER BY dv.DeviceName, s.SlotTime;
*/
