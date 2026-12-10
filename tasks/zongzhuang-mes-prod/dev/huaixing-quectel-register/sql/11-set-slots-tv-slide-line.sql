-- =====================================================================
-- 需求10 · 11：两台新设备定房间「TV成品滑道线」并落槽位 + -1 楼右翼三台顺延
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：电梯是看板图中间那个，两台都放电梯右边，房间名称都叫「TV成品滑道线」；
--   格子不够就补 —— -1 楼由 5 格扩到 7 格（3 左 + 4 右），看板过程同步改（见 12）。
--
-- 槽位换算（n=7）：bid = pos<=3 ? 7-pos+1 : pos-3
--   ⇒ pos 1/2/3 = 左翼（bid 7/6/5），pos 4/5/6/7 = 右翼（bid 1/2/3/4）
--   1 楼仍是 n=3：pos1 = 左（bid3），pos2 = 右内（bid1），pos3 = 右外（bid2）
--
-- 变更明细：
--   -1 楼（保持左右不变，右翼顺延腾出 pos7）：
--     光学模切车间 2CC68283E7CB  pos 3 → 4（右内）
--     光学原材仓   2CC68283E7D5  pos 4 → 5
--     光学印刷车间 2CC68283E684  pos 5 → 6
--     TV成品滑道线 2CC68283E954  LocationNo 空 → 7（右外），Location 填房间名
--   1 楼：
--     TV成品滑道线 2CC68283EC9D  LocationNo 空 → 2（右内），Location 填房间名
--
-- 更新顺序：先 5→6、再 4→5、再 3→4，避免中间态出现同层同号。
-- 幂等：按 SN + 预期原值更新，重复执行不会二次顺延。
-- 只改 LocationNo / Location / ModifyDate，不动 SN / Floor / Platform / 型号。
--
-- 回滚：rollback/11-set-slots-tv-slide-line-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

-- 1) -1 楼右翼三台顺延（倒序更新）
UPDATE dbo.TemperatureDevice
SET    LocationNo = 6, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E684' AND Floor = -1 AND ISNULL(LocationNo, 0) = 5;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 5, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7D5' AND Floor = -1 AND ISNULL(LocationNo, 0) = 4;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 4, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7CB' AND Floor = -1 AND ISNULL(LocationNo, 0) = 3;

-- 2) 两台新设备落槽位 + 房间名
UPDATE dbo.TemperatureDevice
SET    LocationNo = 7,
       Location   = N'TV成品滑道线',
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E954' AND Floor = -1 AND LocationNo IS NULL;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 2,
       Location   = N'TV成品滑道线',
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283EC9D' AND Floor = 1 AND LocationNo IS NULL;

-- 核对：-1 / 1 楼按槽位列出
SELECT Floor, LocationNo, RTRIM(SN) AS SN, DeviceName, Location, Platform
FROM   dbo.TemperatureDevice
WHERE  Floor IN (-1, 1) AND IsCancel = 0
ORDER  BY Floor, LocationNo;
