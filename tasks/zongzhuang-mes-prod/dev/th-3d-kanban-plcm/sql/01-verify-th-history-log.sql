-- =====================================================================
-- 需求 1 验收查询（只读）：确认温湿度历史落库是否生效
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 用法：发布后先看【A】开关状态，再看【B】最近 30 分钟是否有新历史行。
--       【B】无行 = 开关已开但 PLC 采集链路仍无新读数（现场问题，不是 SQL 问题）。
-- 注意：历史表里的值是点位值 ÷ 10，取 °C / %RH 要 ×10 还原。
-- =====================================================================
SET NOCOUNT ON;

-- 【A】五台设备 D12/D14 的开关与最后一次读数
SELECT m.EquipmentNumber,
       w.WorkcenterName,
       i.AddressRW,
       i.AddressDesc,
       i.IsWritePLC_ReadAndWriteItemLog AS LogOn,
       i.WritePLC_ReadAndWriteItemLogTime AS LastLogTime,
       TRY_CAST(i.ReadValue AS FLOAT) AS PointValue,
       i.UpdateTime AS PointUpdateTime
FROM   dbo.PLC_ReadAndWriteItem i
INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId = i.PLC_ReadAndWriteId
LEFT JOIN dbo.Workcenter w ON w.WorkcenterId = m.WorkcenterId
WHERE  m.EquipmentNumber IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ4F8-2M', 'SZ5F1M', 'SZ5F7M')
  AND  i.AddressRW IN ('D12', 'D14')
ORDER BY m.EquipmentNumber, i.AddressRW;

-- 【B】最近 30 分钟各设备各点位落库行数（采样周期 5 分钟，正常应有 6 行/点位）
SELECT m.EquipmentNumber,
       l.AddressRW,
       COUNT(*) AS Rows30Min,
       MAX(l.CreateDate) AS LastLogTime,
       MAX(TRY_CAST(l.ReadValue AS FLOAT)) * 10 AS LastValueReal   -- ×10 还原为 °C / %RH
FROM   dbo.PLC_ReadAndWriteItemLog l
INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId = l.PLC_ReadAndWriteId
WHERE  m.EquipmentNumber IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ4F8-2M', 'SZ5F1M', 'SZ5F7M')
  AND  l.AddressRW IN ('D12', 'D14')
  AND  l.CreateDate >= DATEADD(MINUTE, -30, GETDATE())
GROUP BY m.EquipmentNumber, l.AddressRW
ORDER BY m.EquipmentNumber, l.AddressRW;

-- 【C】按天统计历史行数与日均温度（涨幅与最大/最小/平均统计口径示例）
--       注意：ReadValue ×10 还原；日均用于看板"当天/当月趋势"与统计
SELECT m.EquipmentNumber,
       l.AddressRW,
       CAST(l.CreateDate AS DATE) AS D,
       COUNT(*) AS Cnt,
       MIN(TRY_CAST(l.ReadValue AS FLOAT)) * 10 AS MinValue,
       MAX(TRY_CAST(l.ReadValue AS FLOAT)) * 10 AS MaxValue,
       ROUND(AVG(TRY_CAST(l.ReadValue AS FLOAT)), 3) * 10 AS AvgValue
FROM   dbo.PLC_ReadAndWriteItemLog l
INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId = l.PLC_ReadAndWriteId
WHERE  m.EquipmentNumber IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M')
  AND  l.AddressRW IN ('D12', 'D14')
  AND  l.CreateDate >= DATEADD(DAY, -7, GETDATE())
GROUP BY m.EquipmentNumber, l.AddressRW, CAST(l.CreateDate AS DATE)
ORDER BY m.EquipmentNumber, l.AddressRW, D DESC;
GO
