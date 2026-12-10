/* =====================================================================
   04-rename-dust-particle-devices-rollback.sql
   回滚 04-rename-dust-particle-devices.sql：恢复 5 台 PLCM 设备原名称。
   目标库：总装 MES 正式 zongzhuang-mes-prod
   回滚后：DeviceName / DeviceShortName / Location 恢复为 2026-12-08 上线时的值。
   ===================================================================== */

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'三1线 温湿度 PLCM',
       DeviceShortName = N'三1线 温湿度 PLCM',
       Location        = N'TV总装 三楼1线 Z301',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = '3007667';

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'四11线 温湿度 PLCM',
       DeviceShortName = N'四11线 温湿度 PLCM',
       Location        = N'TV总装 四楼11线 Z411',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ4F1M';

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'四8线 温湿度 PLCM',
       DeviceShortName = N'四8线 温湿度 PLCM',
       Location        = N'TV总线 四楼8线 Z408',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ4F8-1M';

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'五8线 温湿度 PLCM',
       DeviceShortName = N'五8线 温湿度 PLCM',
       Location        = N'TV总装 五楼8线 Z508',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ5F1M';

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'五7线 温湿度 PLCM',
       DeviceShortName = N'五7线 温湿度 PLCM',
       Location        = N'TV总装 五楼7线 Z507',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ5F7M';
