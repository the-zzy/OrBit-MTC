-- =====================================================================
-- 需求10 · 06：两间 A1 房间改名「仓库A1」→「A1 仓库」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：房间名与其它房间保持同一格式（A 号在前），
--   即「A1 仓库」，与「A2 上料组」「A3 恒温房」「A4 仓库办公区」一致。
--
-- 影响 2 行（只改 Location 与 ModifyDate，不动 SN / 楼层 / 槽位 / 型号）：
--   2CC68283E5FD（3 楼 5 号槽）
--   2CC68283E5F9（4 楼 5 号槽）
--
-- 幂等：仅在 Location 仍是「仓库A1」时更新，重复执行结果一致。
-- 回滚：rollback/06-rename-a1-rooms-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    Location   = N'A1 仓库',
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) IN ('2CC68283E5FD', '2CC68283E5F9')
  AND  Location = N'仓库A1';

-- 核对：3/4/5/7 楼按楼层 + 槽位列出
SELECT Floor, LocationNo, RTRIM(SN) AS SN, DeviceName, Location, Platform
FROM   dbo.TemperatureDevice
WHERE  Floor IN (3, 4, 5, 7) AND IsCancel = 0
ORDER  BY Floor, LocationNo;
