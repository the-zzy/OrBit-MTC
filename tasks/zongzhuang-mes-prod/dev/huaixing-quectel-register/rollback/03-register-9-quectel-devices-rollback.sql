-- =====================================================================
-- 需求10 · 03 回滚：删除本次登记的 9 台设备 + 把 3 台 TV 仓库槽位改回 3
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- ⚠️ 顺序：先回滚本文件（台账），再回滚 04（看板过程）。
--    若先回滚看板（3/4/5 楼回到 4 格），pos 5/6 的房间会因超出上限被看板过滤掉。
-- 不删 TemperatureDeviceData / TemperatureDeviceDataWarn 里已写入的历史数据。
-- =====================================================================
SET NOCOUNT ON;

DELETE FROM dbo.TemperatureDevice
WHERE RTRIM(SN) IN ('2CC68283E5FD', '2CC68283E96F', '2CC68283E73F', '2CC68283E5F9',
                    '2CC68283E9FF', '2CC68283E65C', '2CC68283EC9F', '2CC68283E689',
                    '2CC68283E664')
  AND Platform = 'quectel';

UPDATE dbo.TemperatureDevice
SET    LocationNo = 3,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) IN ('C002202076A0', 'C0022020768F', 'C00220207679')
  AND  ISNULL(LocationNo, 0) = 4;
