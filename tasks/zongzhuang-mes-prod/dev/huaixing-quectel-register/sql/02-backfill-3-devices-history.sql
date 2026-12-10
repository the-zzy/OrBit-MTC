-- =====================================================================
-- 需求10 · 02：补齐 3 台怀兴（移远）新设备的历史数据
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 背景：dbo.APIBP_QuectelEnvPull 落库时按 [TH Monitor QuecWindowMinutes]（现值 1440 = 24 小时）
--   过滤 s.RecordDate >= @BeginTime；窗口不可入参覆盖，只读 SysParameter。
--   3 台设备平台侧数据（2026-12-10 14:25 实测）：
--     2CC68283E7CB  21 条，最早 12-10 11:21  → 全在 24 小时内
--     2CC68283E7D5   6 条，最早 12-10 10:57  → 全在 24 小时内
--     2CC68283E684  27 条，最早 12-08 16:22  → **5 条超过 24 小时**，默认窗口拉不到
--   ⇒ 本脚本临时把窗口放大到 4320 分钟（72 小时）跑一遍，再改回原值。
--
-- 幂等：过程落库带 NOT EXISTS (sn, RecordDate)，重复执行不产生重复行。
-- 安全：APIBP_QuectelEnvPull 任何失败都是 RETURN -1 + @I_ReturnMessage，不 RAISERROR，
--   不会中断本批 ⇒ 末尾的「恢复窗口参数」一定会执行。
-- 只拉这 3 台：@I_DeviceKey 指定单台，不影响台账里既有的 3C1ACCF238D6 / 38E9。
--
-- 回滚：sql/02-backfill-3-devices-history-rollback.sql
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

-- 1) 临时放大窗口到 72 小时
UPDATE dbo.SysParameter
SET    ParameterValue = N'4320',
       ModifyDate     = GETDATE()
WHERE  ParameterName = N'[TH Monitor QuecWindowMinutes]';

-- 2) 逐台补拉（@I_DeviceKey 指定单台）
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E7CB',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E7CB Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E7D5',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E7D5 Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E684',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E684 Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

-- 3) 恢复窗口参数原值
UPDATE dbo.SysParameter
SET    ParameterValue = @OldWindow,
       ModifyDate     = GETDATE()
WHERE  ParameterName = N'[TH Monitor QuecWindowMinutes]';

PRINT N'窗口已恢复为：' + @OldWindow;

-- 4) 核对：三台各有多少行、最早/最晚 RecordDate
SELECT RTRIM(sn) AS sn, COUNT(*) AS Cnt, MIN(RecordDate) AS MinRd, MAX(RecordDate) AS MaxRd
FROM   dbo.TemperatureDeviceData
WHERE  RTRIM(sn) IN ('2CC68283E7CB', '2CC68283E7D5', '2CC68283E684')
GROUP  BY RTRIM(sn);
