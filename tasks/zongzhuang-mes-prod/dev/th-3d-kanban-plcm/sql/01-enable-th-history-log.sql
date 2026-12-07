-- =====================================================================
-- 需求 1：总装三至五楼 PLCM 温湿度历史数据落库
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 作用：打开 dbo.PLC_ReadAndWriteItem.IsWritePLC_ReadAndWriteItemLog 开关。
--       dbo.Interface_PLC_ValueSetAndGet（@TypeId='2'）每 5 分钟把
--       PLC_ReadAndWriteItem.ReadValue ÷ 10 写入 dbo.PLC_ReadAndWriteItemLog。
-- 影响：8 行（4 台设备 × D12/D14）。SZ4F8-1M、SZ4F8-2M 开关本来就是 1，不在本次范围。
-- 前置：五台设备当前读数均为陈旧值（最久 2025-12-05），开关打开后仍需现场恢复
--       PLC 采集链路（Modbus 502 可达、采集服务在跑）才会有新历史行。
-- 回滚：01-enable-th-history-log-rollback.sql
-- =====================================================================
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @UpdatedRows INT = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE i
    SET    i.IsWritePLC_ReadAndWriteItemLog = 1,
           i.WritePLC_ReadAndWriteItemLogTime = NULL
    FROM   dbo.PLC_ReadAndWriteItem i
    INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId = i.PLC_ReadAndWriteId
    WHERE  m.EquipmentNumber IN ('3007667', 'SZ4F1M', 'SZ5F1M', 'SZ5F7M')
      AND  i.AddressRW IN ('D12', 'D14')
      AND  i.AddressArea = '温湿A区'
      AND  i.IsEnable = 1
      AND  i.IsCancel = 0
      AND  i.IsWritePLC_ReadAndWriteItemLog = 0;

    SELECT @UpdatedRows = @@ROWCOUNT;

    -- 复核：五台设备的 D12/D14 开关状态
    SELECT m.EquipmentNumber,
           i.PLC_ReadAndWriteItemId,
           i.AddressRW,
           i.AddressDesc,
           i.IsWritePLC_ReadAndWriteItemLog,
           i.WritePLC_ReadAndWriteItemLogTime,
           i.ReadValue,
           i.UpdateTime
    FROM   dbo.PLC_ReadAndWriteItem i
    INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId = i.PLC_ReadAndWriteId
    WHERE  m.EquipmentNumber IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ4F8-2M', 'SZ5F1M', 'SZ5F7M')
      AND  i.AddressRW IN ('D12', 'D14')
    ORDER BY m.EquipmentNumber, i.AddressRW;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT @UpdatedRows AS UpdatedRows;
GO
