-- =====================================================================
-- 需求10 · 15：-1 楼改成 2 左 + 4 右后，右翼四台槽位顺延（pos 4..7 → 3..6）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：-1 楼左翼 2 格、右翼 4 格（n=6，lc=2），消掉左翼那格空房间。
--   挂点 bid = pos<=lc ? n-pos+1 : pos-lc
--   ⇒ pos1/2 = 左翼（bid 6/5），pos3/4/5/6 = 右翼（bid 1/2/3/4）
--
-- 变更（只改 LocationNo / ModifyDate，左翼两台不动）：
--   光学模切车间 2CC68283E7CB  pos 4 → 3（右内）
--   光学原材仓   2CC68283E7D5  pos 5 → 4
--   光学印刷车间 2CC68283E684  pos 6 → 5
--   TV成品滑道线 2CC68283E954  pos 7 → 6（右外）
--
-- 更新顺序：倒序（7→6、6→5、5→4、4→3），避免中间态出现同层同号。
-- 幂等：按 SN + 预期原值更新，重复执行不会二次顺延。
--
-- ⚠️ 顺序：本文件必须先于看板过程 13 发布；回滚时先回滚 13，再回滚本文件。
-- 回滚：rollback/15-reslot-floor-1-leftcount-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 6, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E954' AND Floor = -1 AND ISNULL(LocationNo, 0) = 7;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 5, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E684' AND Floor = -1 AND ISNULL(LocationNo, 0) = 6;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 4, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7D5' AND Floor = -1 AND ISNULL(LocationNo, 0) = 5;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 3, ModifyDate = GETDATE()
WHERE  RTRIM(SN) = '2CC68283E7CB' AND Floor = -1 AND ISNULL(LocationNo, 0) = 4;

-- 核对：-1 楼按槽位列出
SELECT Floor, LocationNo, RTRIM(SN) AS SN, DeviceName, Location
FROM   dbo.TemperatureDevice
WHERE  Floor = -1 AND IsCancel = 0
ORDER  BY LocationNo;
