-- =====================================================================
-- 需求10 · 11 回滚：两台新设备槽位清空 + -1 楼右翼三台槽位改回 3/4/5
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- ⚠️ 顺序：先回滚本文件（台账），再回滚看板过程 12，
--    否则 -1 楼回到 5 格时 pos 6/7 的房间会因超出上限被过滤掉。
-- =====================================================================
SET NOCOUNT ON;

-- 1) 两台新设备槽位清空、房间名恢复占位值
UPDATE dbo.TemperatureDevice
SET    LocationNo = NULL,
       Location   = N'HD-9W_E954',
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E954' AND Floor = -1 AND ISNULL(LocationNo, 0) = 7;

UPDATE dbo.TemperatureDevice
SET    LocationNo = NULL,
       Location   = N'HD-9W_EC9D',
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283EC9D' AND Floor = 1 AND ISNULL(LocationNo, 0) = 2;

-- 2) -1 楼右翼三台改回原槽位（正序更新，避免中间态同层同号）
UPDATE dbo.TemperatureDevice
SET    LocationNo = 3, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7CB' AND Floor = -1 AND ISNULL(LocationNo, 0) = 4;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 4, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7D5' AND Floor = -1 AND ISNULL(LocationNo, 0) = 5;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 5, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E684' AND Floor = -1 AND ISNULL(LocationNo, 0) = 6;
