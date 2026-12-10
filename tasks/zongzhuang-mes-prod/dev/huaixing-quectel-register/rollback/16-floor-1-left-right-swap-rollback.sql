-- =====================================================================
-- 需求10 · 16 回滚：-1 楼房间归属改回对调前
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 回到 16 号脚本发布前的排布：
--   pos1 光学模组仓1 / pos2 光学模组仓2 / pos3 光学模切车间
--   pos4 光学原材仓 / pos5 光学印刷车间 / pos6 TV成品滑道线
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    LocationNo = CASE RTRIM(SN)
                        WHEN '3C1ACCF238E9' THEN 1
                        WHEN '3C1ACCF238D6' THEN 2
                        WHEN '2CC68283E7CB' THEN 3
                        WHEN '2CC68283E7D5' THEN 4
                        WHEN '2CC68283E684' THEN 5
                        WHEN '2CC68283E954' THEN 6
                    END,
       ModifyDate = GETDATE()
WHERE  Floor = -1
  AND  RTRIM(SN) IN ('2CC68283E7CB', '2CC68283E684', '3C1ACCF238E9',
                     '3C1ACCF238D6', '2CC68283E7D5', '2CC68283E954');
