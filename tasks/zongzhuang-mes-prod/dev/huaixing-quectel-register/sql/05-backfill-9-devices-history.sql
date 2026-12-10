-- =====================================================================
-- 需求10 · 05：补齐第二批 9 台怀兴（移远）新设备的历史数据
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 背景：dbo.APIBP_QuectelEnvPull 落库按 [TH Monitor QuecWindowMinutes]（1440 = 24 小时）
--   过滤 s.RecordDate >= @BeginTime，窗口不可入参覆盖、只读 SysParameter。
--   第二批 9 台 2026-12-10 15:42 登记，15:50 / 16:10 两轮常态编排已把 24 小时内的数据拉进来，
--   但**超过 24 小时的记录拉不到**（平台侧 2026-12-10 16:17 实测）：
--     2CC68283E5FD 16 条，超 24h 2 条    2CC68283E96F 5 条，超 24h 3 条
--     2CC68283E5F9 22 条，超 24h 2 条    2CC68283E9FF 5 条，超 24h 2 条
--     2CC68283E65C  5 条，超 24h 3 条    2CC68283EC9F 170 条，超 24h 3 条
--     2CC68283E689  6 条，超 24h 2 条    2CC68283E664 4 条，超 24h 2 条
--     2CC68283E73F  0 条（平台侧就没有数据，无可补）
--   ⇒ 本脚本临时把窗口放大到 4320 分钟（72 小时）跑一遍，再改回原值。
--
-- 幂等：过程落库带 NOT EXISTS (sn, RecordDate)，重复执行不产生重复行。
-- 安全：APIBP_QuectelEnvPull 任何失败都是 RETURN -1 + @I_ReturnMessage，不 RAISERROR，
--   不会中断本批 ⇒ 末尾的「恢复窗口参数」一定会执行。
-- 只拉这 9 台：@I_DeviceKey 指定单台，不影响台账里其它 quectel 设备。
--
-- 回滚：rollback/05-backfill-9-devices-history-rollback.sql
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
            @I_DeviceKey          = '2CC68283E5FD',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E5FD Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E96F',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E96F Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E73F',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E73F Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E5F9',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E5F9 Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E9FF',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E9FF Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E65C',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E65C Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283EC9F',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283EC9F Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E689',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E689 Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

SET @Rc = 0; SET @Msg = N''; SET @Ex = N'';
EXEC @Rc = dbo.APIBP_QuectelEnvPull
            @I_DeviceKey          = '2CC68283E664',
            @I_ReturnMessage      = @Msg OUTPUT,
            @I_ExceptionFieldName = @Ex  OUTPUT;
PRINT N'2CC68283E664 Rc=' + CONVERT(NVARCHAR(10), @Rc) + N' Msg=' + LEFT(ISNULL(@Msg, N''), 200);

-- 3) 恢复窗口参数原值
UPDATE dbo.SysParameter
SET    ParameterValue = @OldWindow,
       ModifyDate     = GETDATE()
WHERE  ParameterName = N'[TH Monitor QuecWindowMinutes]';

PRINT N'窗口已恢复为：' + @OldWindow;

-- 4) 核对：9 台各有多少行、最早/最晚 RecordDate
SELECT RTRIM(sn) AS sn, COUNT(*) AS Cnt, MIN(RecordDate) AS MinRd, MAX(RecordDate) AS MaxRd
FROM   dbo.TemperatureDeviceData
WHERE  RTRIM(sn) IN ('2CC68283E5FD', '2CC68283E96F', '2CC68283E73F', '2CC68283E5F9',
                     '2CC68283E9FF', '2CC68283E65C', '2CC68283EC9F', '2CC68283E689',
                     '2CC68283E664')
GROUP  BY RTRIM(sn);
