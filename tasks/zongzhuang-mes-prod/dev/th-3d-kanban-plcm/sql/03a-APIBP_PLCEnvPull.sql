-- =====================================================================
-- 需求 2：TPDD 温湿度插件 · PLC 数据拉取过程
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 作用：把总装 PLCM 的温湿度写进插件历史表 dbo.TemperatureDeviceData，
--       并按阈值把告警状态变化写进 dbo.TemperatureDeviceDataWarn。
--       看板 dbo.WebAPI_THKanbanFlash 按 TemperatureDevice 挂点、按 TemperatureDeviceData
--       取最新一条，因此本过程一跑，看板就能查到这批设备。
-- 数据源：
--   实时 —— dbo.PLC_ReadAndWrite + dbo.PLC_ReadAndWriteItem 的 D12(温度)/D14(湿度)，
--           ReadValue 已是 °C / %RH；RecordDate 取点位 UpdateTime（采集时间）。
--   历史 —— dbo.PLC_ReadAndWriteItemLog，⚠ 日志值 = 点位值 ÷ 10，写入前必须 ×10；
--           RecordDate 取日志 CreateDate（5 分钟一条）。
-- 阈值：默认温度 18~28℃、湿度 40~70%（与插件里 1weilian / quectel 一致），
--       可用 SysParameter 覆盖：[TH Monitor PLC StdTemperature] / [TH Monitor PLC StdHumidity]，
--       写成 '18-28' 或 '18-28℃' 均可。
-- 幂等：TemperatureDeviceData 上有唯一索引 (sn, RecordDate)，NOT EXISTS 去重；告警同理。
-- 调度：建议与插件其它拉取同频（10 分钟）。本库 SQL Agent 里没有 APIBP_* 作业，
--       1weilian / quectel 的拉取由别处驱动，PLC 这一路挂在哪需运维确认。
-- =====================================================================

IF OBJECT_ID(N'dbo.APIBP_PLCEnvPull', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.APIBP_PLCEnvPull AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[APIBP_PLCEnvPull]
    @I_EndTime      DATETIME      = NULL,   -- 不传取 GETDATE()
    @I_LookbackDays INT           = 7,      -- 仅历史模式用：回溯天数
    @I_HistoryMode  BIT           = 0,      -- 0=只取当前读数（挂在读数过程里用）；1=同时回填 PLC 日志历史
    @I_DeviceList   VARCHAR(500)  = '',     -- 本次处理的设备号，逗号分隔；空 = 台账里全部启用的 PLC 设备
    @I_StateLookbackHours INT      = 24,    -- 告警状态链回看小时数（实时模式用）
    @I_ReturnMessage NVARCHAR(MAX) = N'' OUTPUT
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';

        DECLARE @EndTime    DATETIME = ISNULL(@I_EndTime, GETDATE());
        DECLARE @BeginTime  DATETIME = DATEADD(DAY, -ISNULL(@I_LookbackDays, 0), @EndTime);
        -- 告警状态链回看窗口：历史模式用 @BeginTime（天级）；
        -- 实时模式用 @StateBegin（小时级，默认 24 小时）——
        -- 实时调用不该每次都把整个 7 天窗口全扫一遍。
        DECLARE @StateBegin DATETIME = CASE WHEN ISNULL(@I_HistoryMode, 0) = 1
                                             THEN @BeginTime
                                             ELSE DATEADD(HOUR, -ISNULL(@I_StateLookbackHours, 24), @EndTime) END;

        /* ---------- 1. 台账里的 PLC 设备 ---------- */
        IF OBJECT_ID(N'tempdb..#PlcDev') IS NOT NULL DROP TABLE #PlcDev;
        CREATE TABLE #PlcDev (
            SN CHAR(12) NOT NULL PRIMARY KEY,
            DeviceName NVARCHAR(100) NOT NULL DEFAULT N''
        );

        -- 只处理台账里 Platform='PLC' 且启用的设备；
        -- 传了 @I_DeviceList 时再收窄到本次上传涉及的设备（不把旧设备值顺手落库）。
        INSERT INTO #PlcDev (SN, DeviceName)
        SELECT RTRIM(t.SN), LEFT(ISNULL(t.DeviceName, N''), 100)
        FROM   dbo.TemperatureDevice t WITH (NOLOCK)
        WHERE  t.IsActivity = 1
          AND  ISNULL(t.IsCancel, 0) = 0
          AND  ISNULL(t.Platform, N'1weilian') = N'PLC'
          AND  (ISNULL(@I_DeviceList, N'') = N''
                OR CHARINDEX(N',' + RTRIM(t.SN) + N',', N',' + REPLACE(ISNULL(@I_DeviceList, N''), N' ', N'') + N',') > 0);

        IF NOT EXISTS (SELECT 1 FROM #PlcDev)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:台账 dbo.TemperatureDevice 没有 Platform=PLC 的启用设备，先执行 02-tpdd-register-plc-devices.sql';
            RETURN -1;
        END;

        /* ---------- 2. 阈值（缺省同插件其它来源） ---------- */
        DECLARE @StdT NVARCHAR(50) = N'';
        DECLARE @StdH NVARCHAR(50) = N'';

        SET @StdT = N'';
        SELECT TOP 1 @StdT = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
        FROM   dbo.SysParameter WITH (NOLOCK)
        WHERE  ParameterName = N'[TH Monitor PLC StdTemperature]';
        IF ISNULL(@StdT, N'') = N'' SET @StdT = N'18-28℃';

        SET @StdH = N'';
        SELECT TOP 1 @StdH = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
        FROM   dbo.SysParameter WITH (NOLOCK)
        WHERE  ParameterName = N'[TH Monitor PLC StdHumidity]';
        IF ISNULL(@StdH, N'') = N'' SET @StdH = N'40-70%';

        DECLARE @TLo DECIMAL(6,1) = 18, @THi DECIMAL(6,1) = 28;
        DECLARE @HLo DECIMAL(6,1) = 40, @HHi DECIMAL(6,1) = 70;
        DECLARE @sep INT = 0;
        DECLARE @TLoRaw DECIMAL(6,1) = NULL, @THiRaw DECIMAL(6,1) = NULL;
        DECLARE @HLoRaw DECIMAL(6,1) = NULL, @HHiRaw DECIMAL(6,1) = NULL;

        -- 参数存在但解析不出来时必须报错，不再静默回落成默认阈值：
        -- 静默回落会把「阈值配置写错」伪装成「阈值正常」，现场看不出来。
        SET @sep = CHARINDEX(N'-', @StdT);
        IF @sep > 1
        BEGIN
            SET @TLoRaw = TRY_CONVERT(DECIMAL(6,1), LEFT(@StdT, @sep - 1));
            SET @THiRaw = TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(@StdT, @sep + 1, 20), N'℃', N''));
        END;

        IF @sep > 1 AND (@TLoRaw IS NULL OR @THiRaw IS NULL)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:阈值参数 [TH Monitor PLC StdTemperature] 格式非法：' + @StdT
                                 + N'，应为「下限-上限」（如 18-28 或 18-28℃）';
            RETURN -1;
        END;
        IF @TLoRaw IS NOT NULL AND @THiRaw IS NOT NULL
        BEGIN
            SET @TLo = @TLoRaw;
            SET @THi = @THiRaw;
        END;

        SET @sep = CHARINDEX(N'-', @StdH);
        IF @sep > 1
        BEGIN
            SET @HLoRaw = TRY_CONVERT(DECIMAL(6,1), LEFT(@StdH, @sep - 1));
            SET @HHiRaw = TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(@StdH, @sep + 1, 20), N'%', N''));
        END;

        IF @sep > 1 AND (@HLoRaw IS NULL OR @HHiRaw IS NULL)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:阈值参数 [TH Monitor PLC StdHumidity] 格式非法：' + @StdH
                                 + N'，应为「下限-上限」（如 40-70 或 40-70%）';
            RETURN -1;
        END;
        IF @HLoRaw IS NOT NULL AND @HHiRaw IS NOT NULL
        BEGIN
            SET @HLo = @HLoRaw;
            SET @HHi = @HHiRaw;
        END;

        IF @TLo >= @THi OR @HLo >= @HHi
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:阈值配置非法，温度 ' + CONVERT(NVARCHAR(20), @TLo) + '~' + CONVERT(NVARCHAR(20), @THi)
                                 + N'℃、湿度 ' + CONVERT(NVARCHAR(20), @HLo) + '~' + CONVERT(NVARCHAR(20), @HHi) + N'%';
            RETURN -1;
        END;

        /* ---------- 3. 取数：实时 + 历史 ---------- */
        IF OBJECT_ID(N'tempdb..#Src') IS NOT NULL DROP TABLE #Src;
        CREATE TABLE #Src (
            RowNo       INT IDENTITY(1,1) PRIMARY KEY,
            SN          CHAR(12)      NOT NULL,
            DeviceName  NVARCHAR(100) NOT NULL DEFAULT N'',
            Temperature VARCHAR(20)   NULL,
            Humidity    VARCHAR(20)   NULL,
            RecordDate  DATETIME      NULL,
            Src         VARCHAR(10)   NOT NULL DEFAULT 'RT'
        );

        /* 3.1 实时：点位表 ReadValue 已是 °C / %RH
           读数有就取；没有（点位缺项、已取消、非数值、≤0）就留空，落库时写默认 0 并在 warning 列标 '缺值'。
           转换一律用 TRY_CONVERT：ISNUMERIC 通过但 CAST 仍可能失败的输入不会再报错。
           缺值行的 RecordDate 取整到小时 → 同一小时内重复调用不会一直新增缺值行。 */
        INSERT INTO #Src (SN, DeviceName, Temperature, Humidity, RecordDate, Src)
        SELECT RTRIM(m.EquipmentNumber), p.DeviceName,
               CASE WHEN TRY_CONVERT(DECIMAL(18,2), t.ReadValue) > 0
                    THEN CONVERT(VARCHAR(20), TRY_CONVERT(DECIMAL(18,2), t.ReadValue)) ELSE NULL END,
               CASE WHEN TRY_CONVERT(DECIMAL(18,2), h.ReadValue) > 0
                    THEN CONVERT(VARCHAR(20), TRY_CONVERT(DECIMAL(18,2), h.ReadValue)) ELSE NULL END,
               CASE WHEN TRY_CONVERT(DECIMAL(18,2), t.ReadValue) > 0
                      OR TRY_CONVERT(DECIMAL(18,2), h.ReadValue) > 0
                    THEN COALESCE(t.UpdateTime, h.UpdateTime)
                    ELSE DATEADD(HOUR, DATEDIFF(HOUR, 0, @EndTime), 0)
               END, 'RT'
        FROM   #PlcDev p
        INNER JOIN dbo.PLC_ReadAndWrite m WITH (NOLOCK)
                ON RTRIM(m.EquipmentNumber) = RTRIM(p.SN)
        LEFT JOIN dbo.PLC_ReadAndWriteItem t WITH (NOLOCK)
               ON t.PLC_ReadAndWriteId = m.PLC_ReadAndWriteId
              AND t.AddressRW = 'D12' AND t.AddressDesc = N'温度' AND t.AddressArea LIKE N'温湿%区'
              AND ISNULL(t.IsCancel, 0) = 0 AND ISNULL(t.IsEnable, 0) = 1
        LEFT JOIN dbo.PLC_ReadAndWriteItem h WITH (NOLOCK)
               ON h.PLC_ReadAndWriteId = m.PLC_ReadAndWriteId
              AND h.AddressRW = 'D14' AND h.AddressDesc = N'湿度' AND h.AddressArea LIKE N'温湿%区'
              AND ISNULL(h.IsCancel, 0) = 0 AND ISNULL(h.IsEnable, 0) = 1
        WHERE  m.IsStart = 1 AND m.IsCancel = 0;

        /* 3.2 历史：日志表存的是「上传原值 × 0.1」，写入前还原成点位口径。
           还原系数 = 10 × PYL（点位表 PYL，本批点位 = 1）。
           ⚠ 点位表的值是「上传原值 × Rhythm × PYL」；若该设备所在工单的
             ProductCapacity.Rhythm ≠ 1，历史还原值与实时点位值不等价（回执会提示）。
           口径与实时统一：单点、非法值、非正值不再整条丢弃，缺的写 NULL，
           落库时补 0 并在 warning 列标 '缺值'。 */
        IF ISNULL(@I_HistoryMode, 0) = 1
        BEGIN
            INSERT INTO #Src (SN, DeviceName, Temperature, Humidity, RecordDate, Src)
            SELECT RTRIM(m.EquipmentNumber), p.DeviceName,
                   CASE WHEN MAX(CASE WHEN l.AddressRW = 'D12'
                                     THEN TRY_CONVERT(DECIMAL(18,4), l.ReadValue) END) > 0
                        THEN CONVERT(VARCHAR(20), CAST(ROUND(
                                 MAX(CASE WHEN l.AddressRW = 'D12'
                                          THEN TRY_CONVERT(DECIMAL(18,4), l.ReadValue) END)
                                 * 10 * ISNULL(i.PYL, 1), 2) AS DECIMAL(18,2)))
                        ELSE NULL END,
                   CASE WHEN MAX(CASE WHEN l.AddressRW = 'D14'
                                     THEN TRY_CONVERT(DECIMAL(18,4), l.ReadValue) END) > 0
                        THEN CONVERT(VARCHAR(20), CAST(ROUND(
                                 MAX(CASE WHEN l.AddressRW = 'D14'
                                          THEN TRY_CONVERT(DECIMAL(18,4), l.ReadValue) END)
                                 * 10 * ISNULL(i.PYL, 1), 2) AS DECIMAL(18,2)))
                        ELSE NULL END,
                   l.CreateDate, 'LOG'
            FROM   #PlcDev p
            INNER JOIN dbo.PLC_ReadAndWrite m WITH (NOLOCK)
                    ON RTRIM(m.EquipmentNumber) = RTRIM(p.SN)
            LEFT JOIN dbo.PLC_ReadAndWriteItem i WITH (NOLOCK)
                    ON i.PLC_ReadAndWriteId = m.PLC_ReadAndWriteId
                   AND i.AddressRW = 'D12' AND ISNULL(i.IsCancel, 0) = 0
            INNER JOIN dbo.PLC_ReadAndWriteItemLog l WITH (NOLOCK)
                    ON l.PLC_ReadAndWriteId = m.PLC_ReadAndWriteId
                   AND l.AddressRW IN ('D12', 'D14')
            WHERE  l.CreateDate >= @BeginTime AND l.CreateDate <= @EndTime
            GROUP BY RTRIM(m.EquipmentNumber), p.DeviceName, l.CreateDate, i.PYL;
        END;

        /* ---------- 4. 幂等落库：插件历史表 ---------- */
        INSERT INTO dbo.TemperatureDeviceData
            (TemperatureDeviceDataID, sn, ClientId, deviceName, status, deviceTypes, electricity,
             StdTemperature, temperature, StdHumidity, humidity,
             formaldehyde, tvoc, pm25, pm10, pm100, carbonDioxide, ammonia, light, pressure, ph,
             do1, do2, warning, di1, di2, RecordDate, CreateTime)
        SELECT dbo.Fn_GetObjectPKId(12, N'TemperatureDeviceData', NEXT VALUE FOR dbo.TemperatureDeviceData_PK),
               u.SN, 'PLC', u.DeviceName, 0, '1100000000000010', 0,
               CONVERT(VARCHAR(20), @StdT), ISNULL(u.Temperature, '0'), CONVERT(VARCHAR(20), @StdH), ISNULL(u.Humidity, '0'),
               NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
               0, 0, CASE WHEN u.Temperature IS NULL OR u.Humidity IS NULL THEN N'缺值' ELSE N'' END, N'', N'', u.RecordDate, GETDATE()
        FROM (
            SELECT s.SN, s.DeviceName, s.Temperature, s.Humidity, s.RecordDate,
                   ROW_NUMBER() OVER (PARTITION BY s.SN, s.RecordDate ORDER BY s.Src) AS rn
            FROM   #Src s
            WHERE  s.RecordDate IS NOT NULL
        ) u
        WHERE u.rn = 1
          AND NOT EXISTS (
              SELECT 1 FROM dbo.TemperatureDeviceData d WITH (UPDLOCK, HOLDLOCK)
              WHERE RTRIM(d.sn) = RTRIM(u.SN) AND d.RecordDate = u.RecordDate);

        DECLARE @Added INT = @@ROWCOUNT;

        /* ---------- 5. 告警状态变化落库 ----------
           编码与插件其它来源一致：1 高温 / 2 低温 / 3 高湿 / 4 低湿，
           101/102/103/104 为对应解除。只有状态发生变化才落一条。
           前态口径（2026-12-07 审查后改）：
             - 温湿度各自延续「最近一条有效状态」，缺值（≤0 或无效）不中断前态；
               高温→缺值→正常 会正常写解除，高温→缺值→高温 不重复触发。
             - 首条的前态取种子，种子只认「早于该设备窗口首样本」的告警，
               避免回填或重跑时取到晚于样本的告警而造出错误事件。
             - 高温直接转低温时只写新告警码（与插件既有 quectel 过程一致，不额外写解除）。 */
        IF OBJECT_ID(N'tempdb..#State') IS NOT NULL DROP TABLE #State;
        CREATE TABLE #State (
            sn         CHAR(12)    NOT NULL,
            RecordDate DATETIME    NOT NULL,
            Tv         DECIMAL(9,2) NULL,
            Hv         DECIMAL(9,2) NULL,
            TState     VARCHAR(2)   NULL,
            HState     VARCHAR(2)   NULL,
            PrevT      VARCHAR(2)   NULL,
            PrevH      VARCHAR(2)   NULL
        );

        ;WITH St AS (
            SELECT d.sn, d.RecordDate,
                   TRY_CONVERT(DECIMAL(9,2), d.temperature) AS Tv,
                   TRY_CONVERT(DECIMAL(9,2), d.humidity)    AS Hv
            FROM   dbo.TemperatureDeviceData d WITH (NOLOCK)
            INNER JOIN #PlcDev p ON RTRIM(p.SN) = RTRIM(d.sn)
            WHERE  d.RecordDate >= @StateBegin AND d.RecordDate <= @EndTime
        )
        INSERT INTO #State (sn, RecordDate, Tv, Hv, TState, HState, PrevT, PrevH)
        SELECT s.sn, s.RecordDate, s.Tv, s.Hv,
               CASE WHEN s.Tv IS NULL OR s.Tv <= 0 THEN NULL WHEN s.Tv > @THi THEN '1' WHEN s.Tv < @TLo THEN '2' ELSE '0' END,
               CASE WHEN s.Hv IS NULL OR s.Hv <= 0 THEN NULL WHEN s.Hv > @HHi THEN '3' WHEN s.Hv < @HLo THEN '4' ELSE '0' END,
               NULL, NULL
        FROM   St s;

        -- 快照一份再更新，避免 DML 目标表被同语句子查询引用
        IF OBJECT_ID(N'tempdb..#StateAll') IS NOT NULL DROP TABLE #StateAll;
        SELECT sn, RecordDate, Tv, Hv, TState, HState INTO #StateAll FROM #State;

        UPDATE s
        SET    s.PrevT = ISNULL(prevT.TState, seed.SeedT),
               s.PrevH = ISNULL(prevH.HState, seed.SeedH)
        FROM   #State s
        OUTER APPLY (SELECT TOP 1 x.TState
                     FROM   #StateAll x
                     WHERE  x.sn = s.sn AND x.RecordDate < s.RecordDate AND x.TState IS NOT NULL
                     ORDER BY x.RecordDate DESC) prevT
        OUTER APPLY (SELECT TOP 1 x.HState
                     FROM   #StateAll x
                     WHERE  x.sn = s.sn AND x.RecordDate < s.RecordDate AND x.HState IS NOT NULL
                     ORDER BY x.RecordDate DESC) prevH
        OUTER APPLY (SELECT ISNULL((SELECT TOP 1 CASE WHEN w.WrId IN ('1','2') THEN w.WrId ELSE '0' END
                                      FROM   dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
                                      WHERE  RTRIM(w.SN) = RTRIM(s.sn)
                                        AND  w.WrId IN ('1','2','101','102')
                                        AND  w.RecordDate < (SELECT MIN(x2.RecordDate) FROM #StateAll x2 WHERE x2.sn = s.sn)
                                      ORDER BY w.RecordDate DESC, w.CreateDate DESC), '0') AS SeedT,
                           ISNULL((SELECT TOP 1 CASE WHEN w.WrId IN ('3','4') THEN w.WrId ELSE '0' END
                                      FROM   dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
                                      WHERE  RTRIM(w.SN) = RTRIM(s.sn)
                                        AND  w.WrId IN ('3','4','103','104')
                                        AND  w.RecordDate < (SELECT MIN(x3.RecordDate) FROM #StateAll x3 WHERE x3.sn = s.sn)
                                      ORDER BY w.RecordDate DESC, w.CreateDate DESC), '0') AS SeedH) seed;

        INSERT INTO dbo.TemperatureDeviceDataWarn
            (TemperatureDeviceDataWarnId, SN, DeviceName, WrId, WrData, WarnContent, RecordDate, CreateDate)
        SELECT dbo.Fn_GetObjectPKId(12, N'TemperatureDeviceDataWarn', NEXT VALUE FOR dbo.TemperatureDeviceDataWarn_PK),
               RTRIM(w.sn), ISNULL(p.DeviceName, N''), w.WrId, w.WrData, w.WarnContent, w.RecordDate, GETDATE()
        FROM (
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Tv) AS WrData, '1'   AS WrId, N'高温告警'     AS WarnContent FROM #State s WHERE s.TState = '1' AND ISNULL(s.PrevT, '0') <> '1'
            UNION ALL
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Tv),         '2',   N'低温告警'      FROM #State s WHERE s.TState = '2' AND ISNULL(s.PrevT, '0') <> '2'
            UNION ALL
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Tv),         '101', N'高温告警解除'  FROM #State s WHERE s.TState = '0' AND s.PrevT = '1'
            UNION ALL
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Tv),         '102', N'低温告警解除'  FROM #State s WHERE s.TState = '0' AND s.PrevT = '2'
        ) w
        INNER JOIN #PlcDev p ON RTRIM(p.SN) = RTRIM(w.sn)
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.TemperatureDeviceDataWarn d WITH (UPDLOCK, HOLDLOCK)
            WHERE RTRIM(d.SN) = RTRIM(w.sn) AND d.WrId = w.WrId AND d.RecordDate = w.RecordDate);

        DECLARE @WarnAdded INT = @@ROWCOUNT;

        INSERT INTO dbo.TemperatureDeviceDataWarn
            (TemperatureDeviceDataWarnId, SN, DeviceName, WrId, WrData, WarnContent, RecordDate, CreateDate)
        SELECT dbo.Fn_GetObjectPKId(12, N'TemperatureDeviceDataWarn', NEXT VALUE FOR dbo.TemperatureDeviceDataWarn_PK),
               RTRIM(w.sn), ISNULL(p.DeviceName, N''), w.WrId, w.WrData, w.WarnContent, w.RecordDate, GETDATE()
        FROM (
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Hv) AS WrData, '3'   AS WrId, N'高湿告警'     AS WarnContent FROM #State s WHERE s.HState = '3' AND ISNULL(s.PrevH, '0') <> '3'
            UNION ALL
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Hv),         '4',   N'低湿告警'      FROM #State s WHERE s.HState = '4' AND ISNULL(s.PrevH, '0') <> '4'
            UNION ALL
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Hv),         '103', N'高湿告警解除'  FROM #State s WHERE s.HState = '0' AND s.PrevH = '3'
            UNION ALL
            SELECT s.sn, s.RecordDate, CONVERT(VARCHAR(20), s.Hv),         '104', N'低湿告警解除'  FROM #State s WHERE s.HState = '0' AND s.PrevH = '4'
        ) w
        INNER JOIN #PlcDev p ON RTRIM(p.SN) = RTRIM(w.sn)
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.TemperatureDeviceDataWarn d WITH (UPDLOCK, HOLDLOCK)
            WHERE RTRIM(d.SN) = RTRIM(w.sn) AND d.WrId = w.WrId AND d.RecordDate = w.RecordDate);

        SET @WarnAdded = @WarnAdded + @@ROWCOUNT;

        /* ---------- 6. 回写台账 ModifyDate（兼作最近采集时间信号） ---------- */
        UPDATE t
        SET    t.ModifyDate = GETDATE()
        FROM   dbo.TemperatureDevice t
        INNER JOIN (SELECT SN, MAX(RecordDate) AS MaxDate FROM #Src WHERE RecordDate IS NOT NULL GROUP BY SN) mx
                ON RTRIM(mx.SN) = RTRIM(t.SN)
        WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC';

        /* ---------- 7. 回执 ---------- */
        DECLARE @MissingCnt INT = 0;
        DECLARE @RhythmNote NVARCHAR(300) = N'';

        SELECT @MissingCnt = COUNT(*) FROM #Src
        WHERE Temperature IS NULL OR Humidity IS NULL;

        IF EXISTS (SELECT 1 FROM dbo.PLC_ReadAndWrite m WITH (NOLOCK)
                   INNER JOIN #PlcDev p ON RTRIM(m.EquipmentNumber) = RTRIM(p.SN)
                   LEFT JOIN dbo.MO d WITH (NOLOCK) ON d.MOName = m.MOName
                   LEFT JOIN dbo.ProductCapacity e WITH (NOLOCK)
                          ON e.ProductId = d.ProductId AND e.CapacityName = m.EquipmentType
                   WHERE ISNULL(e.Rhythm, 1) <> 1)
            SET @RhythmNote = N'；注意：有设备所在工单的 ProductCapacity.Rhythm≠1，历史 ×10 还原与实时点位口径不等价，请人工核对';

        SET @I_ReturnMessage = N'ServerMessage:PLC 设备 ' + CAST((SELECT COUNT(*) FROM #PlcDev) AS NVARCHAR(10))
                             + N' 台'
                             + CASE WHEN ISNULL(@I_DeviceList, N'') = N'' THEN N'（未限定，按台账全部）' ELSE N'（按本次上传设备号限定）' END
                             + N'；窗口 ' + CONVERT(NVARCHAR(19), @BeginTime, 120) + N' ~ ' + CONVERT(NVARCHAR(19), @EndTime, 120)
                             + N'；状态链回看 ' + CONVERT(NVARCHAR(19), @StateBegin, 120)
                             + N'；新增历史 ' + CAST(@Added AS NVARCHAR(10))
                             + N' 条；新增告警 ' + CAST(@WarnAdded AS NVARCHAR(10))
                             + N' 条；缺值样本 ' + CAST(@MissingCnt AS NVARCHAR(10))
                             + N' 条；阈值 温度 ' + CONVERT(NVARCHAR(20), @TLo) + N'~' + CONVERT(NVARCHAR(20), @THi)
                             + N'℃、湿度 ' + CONVERT(NVARCHAR(20), @HLo) + N'~' + CONVERT(NVARCHAR(20), @HHi) + N'%'
                             + @RhythmNote;
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum  INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg  NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
            (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES
            (N'APIBP_PLCEnvPull', N'SQL_EXCEPTION', N'CATCH', N'PLC 温湿度拉取异常',
             @ErrNum, @ErrLine, @ErrMsg, NULL);

        SET @I_ReturnMessage = N'ServerMessage:PLC 温湿度拉取异常（' + CAST(@ErrNum AS NVARCHAR(20))
                             + N' 第 ' + CAST(@ErrLine AS NVARCHAR(10)) + N' 行）：' + LEFT(ISNULL(@ErrMsg, N'未知错误'), 300);
        RETURN -1;
    END CATCH
END;
GO
