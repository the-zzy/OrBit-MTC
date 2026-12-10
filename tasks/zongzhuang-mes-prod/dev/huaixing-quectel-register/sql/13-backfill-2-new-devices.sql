-- =====================================================================
-- 需求10 · 13：补齐 2026-12-10 新增 2 台设备的历史数据
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 背景：两台 17:47 登记，17:50 那轮编排已拉到一部分。平台侧 2026-12-10 17:59 实测：
--     2CC68283EC9D  平台 4 条（17:11 ~ 17:44）  MES 4 行
--     2CC68283E954  平台 5 条（17:06 ~ 17:10）  MES 4 行  ← 缺 1 条
--   两台都是今天新建，数据全在 24 小时内；本次仍按老办法把窗口临时放大到 4320（72 小时）
--   逐台重拉一遍，把缺口补上（幂等，已有的行不会重复）。
--
-- 幂等：过程落库带 NOT EXISTS (sn, RecordDate)。
-- 安全：APIBP_QuectelEnvPull 失败一律 RETURN -1 不 RAISERROR，不会中断本批，
--   末尾的「恢复窗口参数」一定执行。
--
-- 回滚：rollback/13-backfill-2-new-devices-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @OldWindow NVARCHAR(200) = N'';
DECLARE @Rc        INT           = 0;
DECLARE @Msg       NVARCHAR(MAX) = N'';
DECLARE @Ex        NVARCHAR(200) = N'';

SELECT @OldWindow = ISNULL(NULLIF(LTRIM(RTRIM(ParameterValue)), N''), LTRIM(RTRIM(ParameterValueEx)))
FROM   dbo.SysParameter
WHERE  ParameterName = N'[TH Monitor QuecWindowMinutes]';

IF ISNULL(@OldWindow, N'') = N'' SET @OldWindow = N'1440';

PRINT N'原窗口（分钟）：' + @OldWindow;

UPDATE dbo.SysParameter
SET    ParameterValue = N'4320',
       ModifyDate     = GETDATE()
WHERE  ParameterName = N'[TH Monitor QuecWindowMinutes]';

EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283EC9D',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283EC9D Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E954',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E954 Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

UPDATE dbo.SysParameter
SET    ParameterValue = @OldWindow,
       ModifyDate     = GETDATE()
WHERE  ParameterName = N'[TH Monitor QuecWindowMinutes]';

PRINT N'窗口已恢复为：' + @OldWindow;

SELECT RTRIM(sn) AS sn, COUNT(*) AS Cnt, MIN(RecordDate) AS MinRd, MAX(RecordDate) AS MaxRd
FROM   dbo.TemperatureDeviceData
WHERE  RTRIM(sn) IN ('2CC68283EC9D', '2CC68283E954')
GROUP  BY RTRIM(sn);
