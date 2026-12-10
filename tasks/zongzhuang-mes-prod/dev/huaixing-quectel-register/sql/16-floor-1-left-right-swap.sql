-- =====================================================================
-- 需求10 · 16：-1 楼左右翼房间对调（模切/印刷在左，模组仓1/2 与原材仓在右）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：-1 楼左翼放「光学模切车间」「光学印刷车间」，
--   右翼放「光学模组仓1」「光学模组仓2」「光学原材仓」+「TV成品滑道线」。
--   看板仍是 2 左 + 4 右（n=6，lc=2），本次只换房间归属，不动看板过程。
--
-- 槽位与翼（bid = pos<=2 ? 6-pos+1 : pos-2）：
--   pos1 = 左外(bid6)  pos2 = 左内(bid5)  pos3 = 右内(bid1)  pos4 = 右(bid2)  pos5 = 右(bid3)  pos6 = 右外(bid4)
--
-- 变更明细（一条 UPDATE 原子完成，避免中间态同层同号）：
--   2CC68283E7CB 光学模切车间  pos 3 → 1（左外）
--   2CC68283E684 光学印刷车间  pos 5 → 2（左内）
--   3C1ACCF238E9 光学模组仓1   pos 1 → 3（右内）
--   3C1ACCF238D6 光学模组仓2   pos 2 → 4（右）
--   2CC68283E7D5 光学原材仓     pos 4 → 5（右）
--   2CC68283E954 TV成品滑道线   pos 6 → 6（不变）
--
-- 幂等：按 SN 绝对赋值，重复执行结果一致。
-- 只改 LocationNo / ModifyDate，不动 SN / Floor / Location / Platform / 型号 / 名称。
-- dbo.TemperatureDevice 只有主键 SN 上的唯一索引，(Floor, LocationNo) 无唯一约束。
--
-- 回滚：rollback/16-floor-1-left-right-swap-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    LocationNo = CASE RTRIM(SN)
                        WHEN '2CC68283E7CB' THEN 1   -- 光学模切车间 → 左外
                        WHEN '2CC68283E684' THEN 2   -- 光学印刷车间 → 左内
                        WHEN '3C1ACCF238E9' THEN 3   -- 光学模组仓1  → 右内
                        WHEN '3C1ACCF238D6' THEN 4   -- 光学模组仓2  → 右
                        WHEN '2CC68283E7D5' THEN 5   -- 光学原材仓    → 右
                        WHEN '2CC68283E954' THEN 6   -- TV成品滑道线  → 右外（不变）
                    END,
       ModifyDate = GETDATE()
WHERE  Floor = -1
  AND  RTRIM(SN) IN ('2CC68283E7CB', '2CC68283E684', '3C1ACCF238E9',
                     '3C1ACCF238D6', '2CC68283E7D5', '2CC68283E954');

-- 核对：-1 楼按槽位列出
SELECT Floor, LocationNo, RTRIM(SN) AS SN, DeviceName, Location
FROM   dbo.TemperatureDevice
WHERE  Floor = -1 AND IsCancel = 0
ORDER  BY LocationNo;
