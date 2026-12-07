-- =====================================================================
-- 回滚：撤销需求 2 的 TPDD 台账新增
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 说明：先删插件历史/告警里这 5 台的行（由 dbo.APIBP_PLCEnvPull 写入），
--       再删台账行。台账 SN 即设备号，按 Platform='PLC' 限定，避免误删他人设备。
-- ⚠ 若看板已引用这 5 台，回滚后看板不再显示该设备。
-- =====================================================================
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

BEGIN TRY
    BEGIN TRANSACTION;

    DELETE FROM dbo.TemperatureDeviceDataWarn
    WHERE SN IN (SELECT RTRIM(SN) FROM dbo.TemperatureDevice WITH (NOLOCK)
                 WHERE ISNULL(Platform, N'1weilian') = N'PLC');
    SELECT @@ROWCOUNT AS DeletedWarnRows;

    DELETE FROM dbo.TemperatureDeviceData
    WHERE sn IN (SELECT RTRIM(SN) FROM dbo.TemperatureDevice WITH (NOLOCK)
                 WHERE ISNULL(Platform, N'1weilian') = N'PLC');
    SELECT @@ROWCOUNT AS DeletedDataRows;

    DELETE FROM dbo.TemperatureDevice
    WHERE ISNULL(Platform, N'1weilian') = N'PLC'
      AND SN IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M');
    SELECT @@ROWCOUNT AS DeletedDeviceRows;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
