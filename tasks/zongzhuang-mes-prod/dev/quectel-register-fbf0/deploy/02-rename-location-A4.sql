-- =====================================================================
-- 总装移远温湿度：5CBA754DFBF0 房间名由「实验室」改为「A4仓库」（纯数据）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径：用户 2026-12-14 确认这台（一层左翼 1 号槽）的房间名就叫「A4仓库」。
--   首次登记时按用户口述写的是「实验室」（01-register-5CBA754DFBF0.sql，已发布）。
--   楼层、槽位、平台、设备类型都不动，只改 Location 和 ModifyDate。
--
-- 定位：主键 SN + Platform='quectel'，全表只有 1 行。
-- 预期影响行数：1（SN 不存在则 0 行，不报错）。
-- 回滚：rollback/02-rename-location-A4.rollback.sql（改回「实验室」）
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET Location   = N'A4仓库',
    ModifyDate = GETDATE()
WHERE RTRIM(SN) = '5CBA754DFBF0'
  AND Platform = 'quectel';
