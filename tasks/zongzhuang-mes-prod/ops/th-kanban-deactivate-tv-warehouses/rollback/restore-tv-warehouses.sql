-- 回滚：恢复 3 台 1weilian TV 仓库设备的激活状态
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 幂等：只改当前 IsActivity=0 且 IsCancel=0 的行；已激活的行不受影响。
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    IsActivity = 1,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) IN ('C002202076A0', 'C0022020768F', 'C00220207679')
  AND  IsActivity = 0
  AND  IsCancel = 0;

-- 核对
SELECT RTRIM(SN) AS SN, Platform, Floor, LocationNo, Location,
       IsActivity, IsCancel, ModifyDate
FROM   dbo.TemperatureDevice
WHERE  RTRIM(SN) IN ('C002202076A0', 'C0022020768F', 'C00220207679')
ORDER  BY Floor;
