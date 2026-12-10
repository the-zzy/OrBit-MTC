/* =====================================================================
   04-rename-dust-particle-devices.sql
   目标库：总装 MES 正式 zongzhuang-mes-prod（OrBitXIZC @ 172.16.8.31）
   目的：2026-12-08 新增的 5 台 PLCM 设备改短名「尘埃粒子1-5」，
         与其它设备命名格式一致（3D 楼宇看板楼层图上的点位标签不再重叠）。
   编号规则（按楼层 + 槽位）：3F-1→1、4F-1→2、4F-2→3、5F-1→4、5F-2→5
   影响对象：dbo.TemperatureDevice，5 行，按主键 SN 定位
   幂等：按 SN 重写固定值，重复执行结果一致
   回滚：04-rename-dust-particle-devices-rollback.sql
   ===================================================================== */

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'尘埃粒子1',
       DeviceShortName = N'尘埃粒子1',
       Location        = N'尘埃粒子1',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = '3007667';   -- 三1线（Floor 3, LocationNo 1）

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'尘埃粒子2',
       DeviceShortName = N'尘埃粒子2',
       Location        = N'尘埃粒子2',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ4F1M';    -- 四11线（Floor 4, LocationNo 1）

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'尘埃粒子3',
       DeviceShortName = N'尘埃粒子3',
       Location        = N'尘埃粒子3',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ4F8-1M';  -- 四8线（Floor 4, LocationNo 2）

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'尘埃粒子4',
       DeviceShortName = N'尘埃粒子4',
       Location        = N'尘埃粒子4',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ5F1M';    -- 五8线（Floor 5, LocationNo 1）

UPDATE dbo.TemperatureDevice
SET    DeviceName      = N'尘埃粒子5',
       DeviceShortName = N'尘埃粒子5',
       Location        = N'尘埃粒子5',
       ModifyDate      = GETDATE()
WHERE  RTRIM(SN) = 'SZ5F7M';    -- 五7线（Floor 5, LocationNo 2）
