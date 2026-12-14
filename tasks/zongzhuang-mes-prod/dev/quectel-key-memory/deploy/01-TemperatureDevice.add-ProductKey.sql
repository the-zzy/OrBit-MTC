-- =====================================================================
-- 总装移远（quectel）温湿度：台账加「命中 productKey 记忆」列
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.TemperatureDevice
--
-- 用途：APIBP_QuectelEnvPull 逐台取数时记住这台上次命中的 productKey，
--   下一轮直接用它，省掉注定失败的那次上游请求。
--   只给取数过程读写，不上台账页面（主视图 / 保存过程 / 元对象字段都不改）。
-- 可重跑：列已存在则跳过。
-- 回滚：rollback/01-TemperatureDevice.add-ProductKey.rollback.sql（删列，人工执行）
-- =====================================================================
IF COL_LENGTH(N'dbo.TemperatureDevice', N'ProductKey') IS NULL
    ALTER TABLE dbo.TemperatureDevice ADD ProductKey VARCHAR(30) NULL;
