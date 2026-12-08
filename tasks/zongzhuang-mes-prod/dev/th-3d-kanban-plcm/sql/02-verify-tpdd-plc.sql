-- =====================================================================
-- 需求 2 验收查询（只读）：确认 TPDD 插件里的 PLC 设备与温湿度历史
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 用法：跑完 dbo.APIBP_PLCEnvPull 之后执行本脚本。
-- 2026-12-08 二轮审查后改：全部查询限定到本批五台设备（@Target），
--   不再按 Platform='PLC' 扫全库（台账里以后可能还有别的 PLC 设备）；
--   补 SupplierDeviceType 与 warning 列；补【F】实时点位 D12/D14 对照。
-- =====================================================================
SET NOCOUNT ON;

DECLARE @Target TABLE (SN CHAR(12) NOT NULL PRIMARY KEY);
INSERT INTO @Target (SN) VALUES
    ('3007667'), ('SZ4F1M'), ('SZ4F8-1M'), ('SZ5F1M'), ('SZ5F7M');

-- 【A】台账：看板挂点只看 Floor + LocationNo；限定本批五台
SELECT t.SN, t.DeviceName, t.DeviceShortName, t.Floor, t.Location, t.LocationNo,
       t.Platform, t.SupplierDeviceType, t.SysPKId,
       t.IsActivity, t.IsCancel, t.CreateDate, t.ModifyDate
FROM   dbo.TemperatureDevice t
WHERE  RTRIM(t.SN) IN (SELECT RTRIM(SN) FROM @Target)
ORDER BY t.Floor, t.LocationNo, t.SN;

-- 【A2】同层槽位互斥校验（看板同层同槽位只挂第一台）
--     注意：目标库是 SQL Server 2016，没有 STRING_AGG（2017 才引入），故用 XML 聚合拼 SN 列表。
SELECT t.Floor, t.LocationNo, COUNT(*) AS DeviceCnt,
       STUFF((SELECT N',' + RTRIM(x.SN)
              FROM (SELECT t2.SN FROM dbo.TemperatureDevice t2
                    WHERE t2.IsActivity = 1 AND ISNULL(t2.IsCancel,0) = 0
                      AND t2.Floor = t.Floor AND t2.LocationNo = t.LocationNo) x
              FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N''), 1, N'') AS SNs
FROM   dbo.TemperatureDevice t
WHERE  t.IsActivity = 1 AND ISNULL(t.IsCancel, 0) = 0
  AND  t.Floor IN (3, 4, 5)
GROUP BY t.Floor, t.LocationNo
HAVING COUNT(*) > 1;

-- 【B】插件历史表：每台最新一条（看板就是取这一条），带 warning 与型号
SELECT d.sn, d.deviceName,
       d.temperature, d.humidity, d.StdTemperature, d.StdHumidity, d.warning,
       d.RecordDate, d.CreateTime
FROM   dbo.TemperatureDeviceData d WITH (NOLOCK)
INNER JOIN (SELECT RTRIM(sn) AS sn, MAX(RecordDate) AS MaxDate
            FROM   dbo.TemperatureDeviceData WITH (NOLOCK)
            WHERE  RTRIM(sn) IN (SELECT RTRIM(SN) FROM @Target)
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
WHERE  RTRIM(d.sn) IN (SELECT RTRIM(SN) FROM @Target)
  AND  d.RecordDate >= DATEADD(DAY, -7, GETDATE())
GROUP BY d.sn, CAST(d.RecordDate AS DATE)
ORDER BY d.sn, D DESC;

-- 【D】告警记录（超限次数统计的来源）
SELECT w.SN, w.WrId, w.WarnContent, w.WrData, w.RecordDate
FROM   dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
WHERE  RTRIM(w.SN) IN (SELECT RTRIM(SN) FROM @Target)
ORDER BY w.SN, w.RecordDate;

-- 【E】按天的超限次数（WrId 1 高温 / 2 低温 / 3 高湿 / 4 低湿，101~104 为解除）
SELECT w.SN, CAST(w.RecordDate AS DATE) AS D,
       SUM(CASE WHEN w.WrId IN ('1','2','3','4') THEN 1 ELSE 0 END) AS ExceedTimes,
       SUM(CASE WHEN w.WrId IN ('101','102','103','104') THEN 1 ELSE 0 END) AS ClearTimes
FROM   dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
WHERE  RTRIM(w.SN) IN (SELECT RTRIM(SN) FROM @Target)
  AND  w.RecordDate >= DATEADD(DAY, -30, GETDATE())
GROUP BY w.SN, CAST(w.RecordDate AS DATE)
ORDER BY w.SN, D DESC;

-- 【F】实时点位 D12/D14 与插件明细最新一条对照
--     实时：PLC_ReadAndWriteItem.ReadValue（已是 °C / %RH）
--     插件：TemperatureDeviceData 的 temperature/humidity（过程内已 ×10 还原）
--     两边应当一致（同一时刻的读数）；不一致说明还原系数或点位取数有偏差。
SELECT p.EquipmentNumber,
       p.Temp_Real, p.Hum_Real, p.PointUpdateTime,
       d.temperature AS Temp_Plugin, d.humidity AS Hum_Plugin, d.RecordDate AS PluginRecordDate,
       CASE WHEN TRY_CONVERT(DECIMAL(9,2), p.Temp_Real) = TRY_CONVERT(DECIMAL(9,2), d.temperature)
             AND TRY_CONVERT(DECIMAL(9,2), p.Hum_Real) = TRY_CONVERT(DECIMAL(9,2), d.humidity)
            THEN N'一致' ELSE N'不一致（看时间戳是否同刻）' END AS CompareResult
FROM (
    SELECT e.EquipmentNumber,
           MAX(CASE WHEN i.AddressArea LIKE N'%温湿%' AND i.AddressDesc = N'温度' THEN i.ReadValue END) AS Temp_Real,
           MAX(CASE WHEN i.AddressArea LIKE N'%温湿%' AND i.AddressDesc = N'湿度' THEN i.ReadValue END) AS Hum_Real,
           MAX(i.UpdateTime) AS PointUpdateTime
    FROM   dbo.PLC_ReadAndWrite e
    JOIN   dbo.PLC_ReadAndWriteItem i ON i.PLC_ReadAndWriteId = e.PLC_ReadAndWriteId
    WHERE  e.EquipmentNumber IN (SELECT RTRIM(SN) FROM @Target)
      AND  i.AddressArea LIKE N'%温湿%'
    GROUP BY e.EquipmentNumber) p
LEFT JOIN dbo.TemperatureDeviceData d WITH (NOLOCK)
       ON RTRIM(d.sn) = RTRIM(p.EquipmentNumber)
      AND d.RecordDate = (SELECT MAX(d2.RecordDate) FROM dbo.TemperatureDeviceData d2 WITH (NOLOCK)
                          WHERE RTRIM(d2.sn) = RTRIM(p.EquipmentNumber))
ORDER BY p.EquipmentNumber;
GO
