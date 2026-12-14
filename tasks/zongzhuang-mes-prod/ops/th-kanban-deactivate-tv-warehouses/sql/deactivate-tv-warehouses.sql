-- 停用 3 台 1weilian TV 仓库设备（总装 3D 温湿度看板「取消激活」）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 实际执行方式：库 MCP table_update（单表 UPDATE），每行 affectedRows=1；
--   这里是等价的可复现脚本，便于留痕与手工复核。
-- 幂等：守卫 IsActivity=1 AND IsCancel=0，已停用的行不会被重复改。
-- 回滚：rollback/restore-tv-warehouses.sql
SET NOCOUNT ON;

UPDATE dbo.TemperatureDevice
SET    IsActivity = 0,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = 'C002202076A0'
  AND  IsActivity = 1
  AND  IsCancel = 0;   -- 三层 TV3楼仓库

UPDATE dbo.TemperatureDevice
SET    IsActivity = 0,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = 'C0022020768F'
  AND  IsActivity = 1
  AND  IsCancel = 0;   -- 四层 TV4楼仓库

UPDATE dbo.TemperatureDevice
SET    IsActivity = 0,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = 'C00220207679'
  AND  IsActivity = 1
  AND  IsCancel = 0;   -- 五层 TV5楼仓库

-- 核对
SELECT RTRIM(SN) AS SN, Platform, Floor, LocationNo, Location,
       IsActivity, IsCancel, ModifyDate
FROM   dbo.TemperatureDevice
WHERE  RTRIM(SN) IN ('C002202076A0', 'C0022020768F', 'C00220207679')
ORDER  BY Floor;
