-- =====================================================================
-- 需求10 · 06 回滚：两间 A1 房间改回「仓库A1」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    Location   = N'仓库A1',
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) IN ('2CC68283E5FD', '2CC68283E5F9')
  AND  Location = N'A1 仓库';
