-- =====================================================================
-- 需求10 · 15 回滚：-1 楼右翼四台槽位改回 4/5/6/7
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- ⚠️ 顺序：先回滚看板过程 13（-1 楼回到 7 格），再回滚本文件。
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 4, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7CB' AND Floor = -1 AND ISNULL(LocationNo, 0) = 3;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 5, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7D5' AND Floor = -1 AND ISNULL(LocationNo, 0) = 4;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 6, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E684' AND Floor = -1 AND ISNULL(LocationNo, 0) = 5;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 7, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E954' AND Floor = -1 AND ISNULL(LocationNo, 0) = 6;
