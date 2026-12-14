-- =====================================================================
-- 基板温湿度：按 SN 列表一次取每台最新一条（空壳）
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
-- 对象：dbo.WebAPI_THDeviceLatest
--
-- 只建空壳（已存在则跳过），真正的定义在 02 里用 ALTER 发布。
-- 空壳返回的列与正式定义一致：SN / temperature / humidity / StdTemperature / StdHumidity / RecordDate。
-- =====================================================================
IF OBJECT_ID(N'dbo.WebAPI_THDeviceLatest', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.WebAPI_THDeviceLatest AS BEGIN SET NOCOUNT ON; SELECT CAST(NULL AS VARCHAR(50)) AS SN, CAST(NULL AS VARCHAR(20)) AS temperature, CAST(NULL AS VARCHAR(20)) AS humidity, CAST(NULL AS VARCHAR(20)) AS StdTemperature, CAST(NULL AS VARCHAR(20)) AS StdHumidity, CAST(NULL AS DATETIME) AS RecordDate; END');
