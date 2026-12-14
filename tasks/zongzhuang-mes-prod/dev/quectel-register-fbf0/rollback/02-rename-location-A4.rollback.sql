-- =====================================================================
-- 回滚：把 5CBA754DFBF0 的房间名改回「实验室」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 删除条件：主键 SN + Platform='quectel' 精确定位，只动 Location 和 ModifyDate。
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET Location   = N'实验室',
    ModifyDate = GETDATE()
WHERE RTRIM(SN) = '5CBA754DFBF0'
  AND Platform = 'quectel';
