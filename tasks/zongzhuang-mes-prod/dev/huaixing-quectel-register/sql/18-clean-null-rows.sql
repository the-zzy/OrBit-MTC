-- =====================================================================
-- 需求10 · 18：清理 TemperatureDeviceData 里的空值行（怀兴/移远设备）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 背景：17 号脚本已让 APIBP_QuectelEnvPull 不再写空值行，但历史已写入的
--   「温度或湿度为 NULL」的行还在（共 108 行）。看板取每间房「最新一条」，
--   遇到这种空值行会判成掉线，故清理。
--
-- 删除条件（精确）：
--   (temperature IS NULL OR humidity IS NULL)
--   AND 该 sn 属于台账里 Platform='quectel' 的设备
-- 只删数据行，不动台账、不动告警表、不动其它来源（1weilian / PLC）的数据。
--
-- 还原：rollback/18-clean-null-rows-restore.sql（发布前由现网数据生成，108 行 INSERT）
-- =====================================================================
SET NOCOUNT ON;

DELETE d
FROM   dbo.TemperatureDeviceData d
WHERE  (d.temperature IS NULL OR d.humidity IS NULL)
  AND  EXISTS (SELECT 1 FROM dbo.TemperatureDevice t
               WHERE RTRIM(t.SN) = RTRIM(d.sn) AND t.Platform = 'quectel');

SELECT @@ROWCOUNT AS DeletedRows;
