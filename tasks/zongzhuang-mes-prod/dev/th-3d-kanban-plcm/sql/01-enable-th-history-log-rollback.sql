-- =====================================================================
-- 回滚：撤销需求 1 的历史落库开关（恢复本次发布前状态）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 说明：发布前这 8 行的 IsWritePLC_ReadAndWriteItemLog 均为 0，
--       WritePLC_ReadAndWriteItemLogTime 均为 NULL，回滚即恢复这两个值。
--       回滚后已写入 dbo.PLC_ReadAndWriteItemLog 的历史行不删除（历史数据保留）。
-- =====================================================================
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @UpdatedRows INT = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE i
    SET    i.IsWritePLC_ReadAndWriteItemLog = 0,
           i.WritePLC_ReadAndWriteItemLogTime = NULL
    FROM   dbo.PLC_ReadAndWriteItem i
    INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId = i.PLC_ReadAndWriteId
    WHERE  m.EquipmentNumber IN ('3007667', 'SZ4F1M', 'SZ5F1M', 'SZ5F7M')
      AND  i.AddressRW IN ('D12', 'D14')
      AND  i.AddressArea = '温湿A区'
      AND  i.IsWritePLC_ReadAndWriteItemLog = 1;

    SELECT @UpdatedRows = @@ROWCOUNT;

    SELECT m.EquipmentNumber,
           i.PLC_ReadAndWriteItemId,
           i.AddressRW,
           i.IsWritePLC_ReadAndWriteItemLog,
           i.WritePLC_ReadAndWriteItemLogTime
    FROM   dbo.PLC_ReadAndWriteItem i
    INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId = i.PLC_ReadAndWriteId
    WHERE  m.EquipmentNumber IN ('3007667', 'SZ4F1M', 'SZ5F1M', 'SZ5F7M')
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
