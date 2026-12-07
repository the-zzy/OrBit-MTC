-- =====================================================================
-- 需求 2 验收查询（只读）：确认 TPDD 插件里的 PLC 设备与温湿度历史
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 用法：跑完 dbo.APIBP_PLCEnvPull 之后执行本脚本。
-- =====================================================================
SET NOCOUNT ON;

-- 【A】台账：看板挂点只看 Floor + LocationNo
SELECT t.SN, t.DeviceName, t.Floor, t.Location, t.LocationNo, t.Platform,
       t.IsActivity, t.IsCancel, t.ModifyDate
FROM   dbo.TemperatureDevice t
WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
ORDER BY t.Floor, t.LocationNo;

-- 【B】插件历史表：每台最新一条（看板就是取这一条）
SELECT d.sn, d.deviceName,
       d.temperature, d.humidity, d.StdTemperature, d.StdHumidity,
       d.RecordDate, d.CreateTime
FROM   dbo.TemperatureDeviceData d WITH (NOLOCK)
INNER JOIN (SELECT RTRIM(sn) AS sn, MAX(RecordDate) AS MaxDate
            FROM   dbo.TemperatureDeviceData WITH (NOLOCK)
            WHERE  sn IN (SELECT RTRIM(SN) FROM dbo.TemperatureDevice WITH (NOLOCK)
                          WHERE ISNULL(Platform, N'1weilian') = N'PLC')
            GROUP BY RTRIM(sn)) m ON RTRIM(m.sn) = RTRIM(d.sn) AND m.MaxDate = d.RecordDate
ORDER BY d.sn;

-- 【C】历史行数与按天最大/最小/平均（看板历史曲线与统计口径）
SELECT d.sn, CAST(d.RecordDate AS DATE) AS D, COUNT(*) AS Cnt,
       MIN(TRY_CONVERT(DECIMAL(9,2), d.temperature)) AS TMin,
       MAX(TRY_CONVERT(DECIMAL(9,2), d.temperature)) AS TMax,
       ROUND(AVG(TRY_CONVERT(DECIMAL(9,2), d.temperature)), 2) AS TAvg,
       MIN(TRY_CONVERT(DECIMAL(9,2), d.humidity))    AS HMin,
       MAX(TRY_CONVERT(DECIMAL(9,2), d.humidity))    AS HMax,
       ROUND(AVG(TRY_CONVERT(DECIMAL(9,2), d.humidity)), 2) AS HAvg
FROM   dbo.TemperatureDeviceData d WITH (NOLOCK)
WHERE  d.sn IN (SELECT RTRIM(SN) FROM dbo.TemperatureDevice WITH (NOLOCK)
                WHERE ISNULL(Platform, N'1weilian') = N'PLC')
  AND  d.RecordDate >= DATEADD(DAY, -7, GETDATE())
GROUP BY d.sn, CAST(d.RecordDate AS DATE)
ORDER BY d.sn, D DESC;

-- 【D】告警记录（超限次数统计的来源）
SELECT w.SN, w.WrId, w.WarnContent, w.WrData, w.RecordDate
FROM   dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
WHERE  w.SN IN (SELECT RTRIM(SN) FROM dbo.TemperatureDevice WITH (NOLOCK)
                WHERE ISNULL(Platform, N'1weilian') = N'PLC')
ORDER BY w.SN, w.RecordDate;

-- 【E】按天的超限次数（WrId 1 高温 / 2 低温 / 3 高湿 / 4 低湿，101~104 为解除）
SELECT w.SN, CAST(w.RecordDate AS DATE) AS D,
       SUM(CASE WHEN w.WrId IN ('1','2','3','4') THEN 1 ELSE 0 END) AS ExceedTimes,
       SUM(CASE WHEN w.WrId IN ('101','102','103','104') THEN 1 ELSE 0 END) AS ClearTimes
FROM   dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
WHERE  w.SN IN (SELECT RTRIM(SN) FROM dbo.TemperatureDevice WITH (NOLOCK)
                WHERE ISNULL(Platform, N'1weilian') = N'PLC')
  AND  w.RecordDate >= DATEADD(DAY, -30, GETDATE())
GROUP BY w.SN, CAST(w.RecordDate AS DATE)
ORDER BY w.SN, D DESC;
GO
