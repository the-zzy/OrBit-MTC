-- =============================================
-- API_UploadSolderData（Rev16 最简落库版，2026-12-15）
-- Rev16：新增 action SolderPasteTowerThmMonitor（锡膏塔温湿度监控）—— 报文无条码，
--        只把 data.SoldeTemp / data.SoldeHum / data.ClodTemp（兼容 SolderTemp / SolderHum / ColdTemp）
--        连同 location / station / stage / systemId / userId 写入 dbo.SolderPasteTowerThmLog，
--        不校验条码、料号、状态，不做幂等拦截；返回「锡膏塔温湿度记录成功」
-- Rev15：完整原始报文必留痕 —— ① SolderDeviceApiLog 改为每次调用都写（参数为空 / 非 JSON 等早期失败
--        也有留痕行，RequestJson 存设备原始完整报文）；② 新增 @ActionRaw 存设备原始 action 原文，
--        SOLDER_05 的报错文案填原文而非归一化值，定位设备到底发了什么
-- Rev14：回流超时设定改为取自设备报文 data.reflowTimeout（2026-12-11 17:50 实测报文带 "60"），
--        回流成功或幂等命中时都记进返回消息与留痕；只记录，不校验、不设默认值
-- Rev13：搅拌转速落库 —— 入库、搅拌报文带 data.mixspeed 时写入对应表的 MixSpeed 列
--        （AccessoryInRefrigerator / AccessoryStir 补列，见同名 _MTable.sql）；报文没带或非数字写 0
--        再次入库（B 分支）不新增行，转速不更新；幂等命中不落库，转速也不记录
-- Rev12：去掉回流成功消息里的「回流超时设定 48 小时」尾巴 —— 该设定应由设备报文携带，
--        等供应商第一次成功上报带超时设定的回流报文后再做解析记录
-- Rev10：料号反查改查 WW_RMInventory（与 API_GetSolderData Rev7 同口径，不查 VendorDeliveryItemLot、不回退）
-- Rev8：① 料号反查与 API_GetSolderData 对齐
--       ② 入库类动作新增领用卡控：存在有效领用记录时，必须先退回（退回记录或领用已标退瓶）才能入冰箱，否则 SOLDER_26
-- Rev7：回流次数上限 5 次 —— 同一条码成功落库的 ReflowSolder 累计达 5 次后返回 SOLDER_25
--       （次数从 dbo.SolderDeviceApiLog 统计：Action=REFLOWSOLDER 且已落库的行；上限值见 @ReflowMax）
-- Rev6：新增 ReflowSolder（回流）—— 本质就是二次入冰箱，与 FreezerSolder 走同一套入库逻辑
--       （已有入冰箱记录 -> 再次入库分支；无记录 -> 首次入库）；不新建回焊表
-- Rev5：入库分支新增空瓶回收卡控（SOLDER_24），与 API_GetSolderData Rev5 同口径
--       —— 已空瓶回收的条码不再走「再次入库」，避免把空瓶复活成在冰箱状态
-- 口径：MES 只保存数据，业务控制交给设备侧
--   FreezerSolder   = 入冰箱 -> dbo.AccessoryInRefrigerator
--   DefrosterSolder = 出冰箱 -> dbo.AccessoryOutRefrigerator (+ AccessoryInRefrigerator.IsOut)
--   MixerSolder     = 搅拌   -> dbo.AccessoryStir
-- 不做：员工号校验、必须有入冰箱记录、4 小时规则、解冻时限、空瓶未回收
--       ResourceId / WorkcenterId / 工位映射（设备报文没有 MES 主键）
-- 幂等：回温/搅拌按「目标表已有该条码 IsCancel=0 的记录」；
--       入库按 5 分钟时间窗（窗口内 -> 幂等成功；超窗 -> 再次入库，不是重复上报）
-- 料号：按条码从 dbo.WW_RMInventory 反查（与 API_GetSolderData 同口径），
--       查不到 -> 报「批号不存在」，不写 ProductId=NULL
-- 领用：入库类动作若存在有效领用记录，必须先退回（退回记录或领用已标退瓶）才能入冰箱，否则 SOLDER_26
-- UserId：按工号查 dbo.SysUser.EmployeeNo，查不到留空、不报错
-- 回滚脚本：API_UploadSolderData.rev16-thm.rollback.sql
-- =============================================
ALTER PROCEDURE [dbo].[API_UploadSolderData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @InputParParameter NVARCHAR(MAX) = ''  --传入的整包 JSON 报文
AS
BEGIN

    SET NOCOUNT ON;

    -- ---------- 变量 ----------
    DECLARE @ActionKey NVARCHAR(50) = '';        -- FREEZERSOLDER / DEFROSTERSOLDER / MIXERSOLDER / REFLOWSOLDER
    DECLARE @ActionRaw NVARCHAR(100) = '';       -- 设备原始 action 原文（未归一化），报错与留痕用
    DECLARE @PluginCommand NVARCHAR(10) = '';    -- 对应人工插件：AIFT / AORT / AGUA
    DECLARE @Barcode NVARCHAR(100) = '';
    DECLARE @OperatorNo NVARCHAR(50) = '';
    DECLARE @Station NVARCHAR(50) = '';
    DECLARE @Location NVARCHAR(50) = '';
    DECLARE @Stage NVARCHAR(50) = '';
    DECLARE @SystemId NVARCHAR(50) = '';
    DECLARE @Lang CHAR(1) = '2';                 -- 1=英文 2=中文
    DECLARE @RequestTimeStr NVARCHAR(50) = '';
    DECLARE @EventTime DATETIME = NULL;
    DECLARE @ProductId CHAR(12) = '';
    DECLARE @UserId CHAR(12) = '';
    DECLARE @IdemKey NVARCHAR(200) = NULL;       -- action|条码|requestTime（仅留痕，不做唯一键）
    DECLARE @LogId CHAR(12) = '';
    DECLARE @TargetTable NVARCHAR(100) = '';
    DECLARE @TargetPKId CHAR(12) = '';
    DECLARE @ErrCode NVARCHAR(20) = NULL;
    DECLARE @ErrText NVARCHAR(500) = '';
    DECLARE @Message NVARCHAR(1000) = '';
    DECLARE @HasLogRow BIT = 0;
    DECLARE @IsIdempotent BIT = 0;
    DECLARE @IsReIn BIT = 0;                 -- 入库：超幂等窗口的再次入库（退回冰箱）
    DECLARE @IsFridgeIn BIT = 0;             -- 入库类动作：FreezerSolder（入库）/ ReflowSolder（回流 = 二次入冰箱）
    DECLARE @ReflowMax INT = 5;              -- 回流次数上限（业务口径：一瓶最多回流 5 次）
    DECLARE @ReflowCount INT = 0;            -- 该条码已成功落库的回流次数
    DECLARE @MixSpeedStr NVARCHAR(50) = '';  -- 设备报文 data.mixspeed 原文（字符串，如 "800"）
    DECLARE @MixSpeed DECIMAL(18,2) = 0;     -- 搅拌转速（rpm）；报文没带或非数字时为 0
    DECLARE @ReflowTimeoutStr NVARCHAR(50) = '';  -- 回流超时设定（小时），取自设备报文 data.reflowTimeout；只记录，不校验
    DECLARE @IdemWindowMinutes INT = 5;      -- 入库幂等窗口（分钟）
    DECLARE @IsThmMonitor BIT = 0;           -- 锡膏塔温湿度监控：只落温湿度，不校验条码/料号
    DECLARE @SolderTempStr NVARCHAR(50) = '';
    DECLARE @SolderHumStr NVARCHAR(50) = '';
    DECLARE @ColdTempStr NVARCHAR(50) = '';
    DECLARE @SolderTemp DECIMAL(18,2) = NULL;
    DECLARE @SolderHum DECIMAL(18,2) = NULL;
    DECLARE @ColdTemp DECIMAL(18,2) = NULL;
    DECLARE @Pk CHAR(12) = '';
    DECLARE @ErrNum INT = 0;
    DECLARE @ErrLine INT = 0;
    DECLARE @ErrMsg NVARCHAR(4000) = '';

    BEGIN TRY

        /* =========================================================
           1. 参数与报文
           ========================================================= */
        IF ISNULL(@InputParParameter, '') = ''
            SET @ErrCode = N'SOLDER_02';
        ELSE
        BEGIN
            -- 报文留档（xml_tmp 是现场排查样本的唯一来源，保持原样写入）
            INSERT INTO dbo.xml_tmp ( xmlcol, TriggerProcedure, CreateDate )
            VALUES  ( @InputParParameter, OBJECT_NAME(@@PROCID), GETDATE() );

            IF ISJSON(@InputParParameter) = 0
                SET @ErrCode = N'SOLDER_03';
        END;

        /* =========================================================
           2. 解析（报文是合法 JSON 就尽力解析；非 JSON 时跳过，避免 JSON_VALUE 报错）
           ========================================================= */
        IF ISNULL(@InputParParameter, '') <> '' AND ISJSON(@InputParParameter) = 1
        BEGIN
            SELECT @Barcode = ISNULL(JSON_VALUE(@InputParParameter, '$.data.sn'), '');
            IF ISNULL(@Barcode, '') = ''
                SELECT @Barcode = ISNULL(JSON_VALUE(@InputParParameter, '$.sn'), '');
            IF ISNULL(@Barcode, '') = ''
                SELECT @Barcode = ISNULL(JSON_VALUE(@InputParParameter, '$.data.LotSN'), '');
            IF ISNULL(@Barcode, '') = ''
                SELECT @Barcode = ISNULL(JSON_VALUE(@InputParParameter, '$.LotSN'), '');

            SELECT @OperatorNo = ISNULL(JSON_VALUE(@InputParParameter, '$.userId'), '');
            IF ISNULL(@OperatorNo, '') = ''
                SELECT @OperatorNo = ISNULL(JSON_VALUE(@InputParParameter, '$.data.userId'), '');

            SELECT @Station = ISNULL(JSON_VALUE(@InputParParameter, '$.data.station'), '');
            SELECT @Location = ISNULL(JSON_VALUE(@InputParParameter, '$.data.location'), '');
            SELECT @Stage = ISNULL(JSON_VALUE(@InputParParameter, '$.data.stage'), '');
            SELECT @SystemId = ISNULL(JSON_VALUE(@InputParParameter, '$.data.systemId'), '');
            SELECT @RequestTimeStr = ISNULL(JSON_VALUE(@InputParParameter, '$.requestTime'), '');

            IF ISNULL(JSON_VALUE(@InputParParameter, '$.language'), '') = '1'
                SET @Lang = '1'
            ELSE
                SET @Lang = '2';

            -- 事件时间：回温落 AccessoryOutRefrigerator.CreateDate（领用/搅拌 4 小时起点）；异常时退回服务器时间
            IF ISNULL(@RequestTimeStr, '') <> '' AND ISNULL(@RequestTimeStr, '') <> '0'
            BEGIN
                SET @EventTime = TRY_CONVERT(DATETIME, @RequestTimeStr, 126);
                IF @EventTime IS NULL
                    SET @EventTime = TRY_CONVERT(DATETIME, @RequestTimeStr, 120);
            END;
            IF @EventTime IS NULL
                SET @EventTime = GETDATE();

            -- 动作归一化（兼容大写）；原始 action 另存一份，报错时能看出设备到底发了什么
            SELECT @ActionRaw = ISNULL(JSON_VALUE(@InputParParameter, '$.action'), '');
            SET @ActionKey = UPPER(LTRIM(RTRIM(@ActionRaw)));
            IF @ActionKey = 'FREEZER'
                SET @ActionKey = N'FREEZERSOLDER';
            IF @ActionKey = 'DEFROSTER'
                SET @ActionKey = 'DEFROSTERSOLDER';
            IF @ActionKey = 'MIXER'
                SET @ActionKey = 'MIXERSOLDER';
            IF @ActionKey = 'REFLOW'
                SET @ActionKey = 'REFLOWSOLDER';

            -- 回流报文没有 data.stage，只有 data.reflowStage；留痕时补到 DeviceStage
            IF ISNULL(@Stage, '') = ''
                SELECT @Stage = ISNULL(JSON_VALUE(@InputParParameter, '$.data.reflowStage'), '');

            -- 搅拌转速：入库、搅拌报文都可能带 data.mixspeed；有就落库，没有就写 0
            SELECT @MixSpeedStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.mixspeed'), '');
            SET @MixSpeed = ISNULL(TRY_CONVERT(DECIMAL(18,2), NULLIF(LTRIM(RTRIM(@MixSpeedStr)), '')), 0);

            -- 回流超时设定（小时）：取自设备报文 data.reflowTimeout；只记录，不校验、不设默认值
            SELECT @ReflowTimeoutStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.reflowTimeout'), '');

            -- 锡膏塔温湿度监控：报文没有条码，解析三个测量值（兼容设备字段拼写）
            IF @ActionKey = 'SOLDERPASTETOWERTHMMONITOR'
                SET @IsThmMonitor = 1;

            IF @IsThmMonitor = 1
            BEGIN
                SELECT @SolderTempStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.SoldeTemp'), '');
                IF ISNULL(@SolderTempStr, '') = ''
                    SELECT @SolderTempStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.SolderTemp'), '');
                SELECT @SolderHumStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.SoldeHum'), '');
                IF ISNULL(@SolderHumStr, '') = ''
                    SELECT @SolderHumStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.SolderHum'), '');
                SELECT @ColdTempStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.ClodTemp'), '');
                IF ISNULL(@ColdTempStr, '') = ''
                    SELECT @ColdTempStr = ISNULL(JSON_VALUE(@InputParParameter, '$.data.ColdTemp'), '');

                SET @SolderTemp = TRY_CONVERT(DECIMAL(18,2), NULLIF(LTRIM(RTRIM(@SolderTempStr)), ''));
                SET @SolderHum  = TRY_CONVERT(DECIMAL(18,2), NULLIF(LTRIM(RTRIM(@SolderHumStr)), ''));
                SET @ColdTemp   = TRY_CONVERT(DECIMAL(18,2), NULLIF(LTRIM(RTRIM(@ColdTempStr)), ''));
            END;

            -- 入库类动作（入库 / 回流）走同一套逻辑
            IF @ActionKey IN ('FREEZERSOLDER', 'REFLOWSOLDER')
                SET @IsFridgeIn = 1;

            IF @ActionKey IN ('FREEZERSOLDER', 'REFLOWSOLDER')
                SET @PluginCommand = 'AIFT';
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                SET @PluginCommand = 'AORT';
            ELSE IF @ActionKey = 'MIXERSOLDER'
                SET @PluginCommand = 'AGUA';

            IF @IsThmMonitor = 1
                SET @IdemKey = @ActionKey + N'|' + @Location + N'|' + @RequestTimeStr;
            ELSE
                SET @IdemKey = @ActionKey + N'|' + @Barcode + N'|' + @RequestTimeStr;
        END;

        /* =========================================================
           3. 留痕（每次调用都留一行：RequestJson 存设备原始完整报文，
              参数为空 / 非 JSON / 缺条码 / 未知动作等失败也要能查到）
           ========================================================= */
        BEGIN
            BEGIN TRY
                SET @LogId = RIGHT('000000000000' + CONVERT(VARCHAR(20), NEXT VALUE FOR dbo.SolderDeviceApiLog_PK), 12);
                INSERT INTO dbo.SolderDeviceApiLog
                    ( LogId, ProcName, Action, PluginCommand, AccessoryBarcodeScan, IdempotencyKey, EventTime, IsSuccess,
                      ErrorCode, Message, TargetTable, TargetPKId, DeviceStation, DeviceLocation, DeviceStage, OperatorNo, RequestJson, CreateDate )
                VALUES
                    ( @LogId, 'API_UploadSolderData', @ActionKey, @PluginCommand, @Barcode, @IdemKey, @EventTime, 0,
                      NULL, NULL, NULL, NULL, @Station, @Location, @Stage, @OperatorNo, @InputParParameter, GETDATE() );
                SET @HasLogRow = 1;
            END TRY
            BEGIN CATCH
                -- 留痕表不可用时不阻断业务
                SET @LogId = '';
                SET @HasLogRow = 0;
            END CATCH;
        END;

        /* =========================================================
           4. 校验（只做存在性与状态，不做业务控制）
           ========================================================= */
        IF @ErrCode IS NULL AND @IsThmMonitor = 0
        BEGIN
            IF ISNULL(@Barcode, '') = ''
                SET @ErrCode = N'SOLDER_04';
            ELSE IF @ActionKey NOT IN ('FREEZERSOLDER', 'DEFROSTERSOLDER', 'MIXERSOLDER', 'REFLOWSOLDER')
                SET @ErrCode = N'SOLDER_05';
        END;

        -- 入库资格卡控（与 API_GetSolderData Rev5 同口径）：
        -- 已空瓶回收（车间 / 仓库任一 IsCancel = 0）的条码不能再入库，
        -- 否则会走「再次入库」分支把已回收的空瓶复活成在冰箱状态
        IF @ErrCode IS NULL AND @IsFridgeIn = 1
        BEGIN
            IF EXISTS ( SELECT 1 FROM dbo.AccessoryPlantEmptyRecoveryBottle
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
               OR EXISTS ( SELECT 1 FROM dbo.AccessoryEmptyBottleRecovery
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
                SET @ErrCode = N'SOLDER_24';
        END;

        -- 幂等：目标表已有该条码的有效记录（人工已做过的动作同样算命中）；温湿度监控每次都记
        IF @ErrCode IS NULL AND @IsThmMonitor = 0
        BEGIN
            -- 入库：只有窗口内的记录才算重复上报（窗口取值待业务确认，现取 5 分钟）
            IF @IsFridgeIn = 1 AND EXISTS (
                    SELECT 1 FROM dbo.AccessoryInRefrigerator
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0
                      AND CreateDate >= DATEADD(MINUTE, -@IdemWindowMinutes, GETDATE()))
                SET @IsIdempotent = 1;
            ELSE IF @ActionKey = 'DEFROSTERSOLDER' AND EXISTS (
                    SELECT 1 FROM dbo.AccessoryOutRefrigerator
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0)
                SET @IsIdempotent = 1;
            ELSE IF @ActionKey = 'MIXERSOLDER' AND EXISTS (
                    SELECT 1 FROM dbo.AccessoryStir
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0)
                SET @IsIdempotent = 1;
        END;

        -- 入库：已有有效记录但超出幂等窗口 -> 再次入库（退回冰箱），不是重复上报
        IF @ErrCode IS NULL AND @IsFridgeIn = 1 AND @IsIdempotent = 0
            AND EXISTS (SELECT 1 FROM dbo.AccessoryInRefrigerator
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0)
            SET @IsReIn = 1;

        -- 回流次数上限：同一条码已成功落库的回流次数达上限则拒绝
        -- 统计口径：留痕表里 Action = REFLOWSOLDER 且已落库（TargetTable = AccessoryInRefrigerator）的行
        IF @ErrCode IS NULL AND @IsIdempotent = 0 AND @ActionKey = 'REFLOWSOLDER'
        BEGIN
            SELECT @ReflowCount = COUNT(*)
            FROM dbo.SolderDeviceApiLog
            WHERE Action = 'REFLOWSOLDER'
              AND AccessoryBarcodeScan = @Barcode
              AND IsSuccess = 1
              AND TargetTable = 'AccessoryInRefrigerator';

            IF @ReflowCount >= @ReflowMax
                SET @ErrCode = N'SOLDER_25';
        END;

        -- 领用卡控（入库类动作）：存在有效领用记录时，必须先退回才能入冰箱
        -- 「已退回」= 有锡膏退回记录（AccessoryBackspace），或领用记录上已标退瓶（BottleIsReturn = 1）
        IF @ErrCode IS NULL AND @IsFridgeIn = 1 AND @IsIdempotent = 0
        BEGIN
            IF EXISTS ( SELECT 1 FROM dbo.AccessoryGetUse
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
               AND NOT EXISTS ( SELECT 1 FROM dbo.AccessoryBackspace
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
               AND NOT EXISTS ( SELECT 1 FROM dbo.AccessoryGetUse
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 AND BottleIsReturn = 1 )
                SET @ErrCode = N'SOLDER_26';
        END;

        -- 料号反查 + UserId 反查（查不到料号报错；查不到账号留空）
        -- 料号口径与 API_GetSolderData 一致：只查 WW_RMInventory
        IF @ErrCode IS NULL AND @IsIdempotent = 0 AND @IsThmMonitor = 0
        BEGIN
            SET @ProductId = '';
            SELECT TOP 1 @ProductId = ISNULL(ProductId, '')
            FROM dbo.WW_RMInventory
            WHERE LotSN = @Barcode
            ORDER BY WWId;

            IF ISNULL(@ProductId, '') = ''
                SET @ErrCode = N'SOLDER_16';
            ELSE
            BEGIN
                SET @UserId = '';
                SELECT TOP 1 @UserId = ISNULL(UserId, '')
                FROM dbo.SysUser
                WHERE EmployeeNo = @OperatorNo;
            END;
        END;

        /* =========================================================
           5. 落库
           ========================================================= */
        IF @ErrCode IS NULL AND @IsIdempotent = 0
        BEGIN
            IF @IsThmMonitor = 1
            BEGIN
                -- 锡膏塔温湿度记录：只落新表，不碰条码相关业务表
                SET @TargetTable = 'SolderPasteTowerThmLog';
                SET @Pk = dbo.Fn_GetObjectPKId(12, 'SolderPasteTowerThmLog', NEXT VALUE FOR dbo.SolderPasteTowerThmLog_PK);
                INSERT INTO dbo.SolderPasteTowerThmLog
                    ( ThmLogId, DeviceLocation, DeviceStation, DeviceStage, SystemId, OperatorNo,
                      SolderTemp, SolderHum, ColdTemp, EventTime )
                VALUES
                    ( @Pk, @Location, @Station, @Stage, @SystemId, @OperatorNo,
                      @SolderTemp, @SolderHum, @ColdTemp, @EventTime );
                SET @TargetPKId = @Pk;
            END
            ELSE IF @IsFridgeIn = 1
            BEGIN
                SET @TargetTable = 'AccessoryInRefrigerator';

                IF @IsReIn = 1
                BEGIN
                    -- B 分支：再次入库（退回冰箱）—— 入冰箱记录不新增，只刷新
                    -- 之前的出冰箱记录失效（影响 48 小时未领用与解冻状态口径）
                    UPDATE dbo.AccessoryOutRefrigerator
                    SET IsCancel = 1, IsUsed = 1
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0;

                    UPDATE dbo.AccessoryInRefrigerator
                    SET CreateDate = GETDATE(), IsOut = 0
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0;

                    SET @TargetPKId = '';
                    SELECT TOP 1 @TargetPKId = AccessoryInRefrigeratorId
                    FROM dbo.AccessoryInRefrigerator
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0
                    ORDER BY CreateDate DESC;
                END
                ELSE
                BEGIN
                    -- A 分支：首次入库
                    SET @Pk = dbo.Fn_GetObjectPKId(12, 'AccessoryInRefrigerator', NEXT VALUE FOR dbo.AccessoryInRefrigerator_PK);
                    INSERT INTO dbo.AccessoryInRefrigerator
                        ( AccessoryInRefrigeratorId, AccessoryBarcodeScan, ProductId, ScanOperator,
                          ResourceId, UserId, CreateDate, MixSpeed )
                    VALUES
                        ( @Pk, @Barcode, @ProductId, @OperatorNo, '', @UserId, GETDATE(), @MixSpeed );
                    SET @TargetPKId = @Pk;

                    -- 出冰箱记录标记为已用（48 小时未领用口径依赖此位）
                    UPDATE dbo.AccessoryOutRefrigerator
                    SET IsUsed = 1
                    WHERE AccessoryBarcodeScan = @Barcode AND IsUsed = 0;
                END;
            END
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
            BEGIN
                SET @TargetTable = 'AccessoryOutRefrigerator';

                SET @Pk = dbo.Fn_GetObjectPKId(12, 'AccessoryOutRefrigerator', NEXT VALUE FOR dbo.AccessoryOutRefrigerator_PK);
                -- 2026-12-11 CreateDate 取报文 requestTime（设备实际回温时刻），领用/搅拌的 4 小时从这里算。
                -- 设备时间超前 5 分钟或早于 30 天视为异常，退回服务器时间；IsUsed / IsCancel 仍走表默认值
                DECLARE @OutRefCreateDate DATETIME = CASE
                    WHEN @EventTime BETWEEN DATEADD(DAY, -30, GETDATE()) AND DATEADD(MINUTE, 5, GETDATE())
                         THEN @EventTime ELSE GETDATE() END;
                INSERT INTO dbo.AccessoryOutRefrigerator
                    ( AccessoryOutRefrigeratorId, AccessoryBarcodeScan, ProductId, ScanOperator,
                      ResourceId, UserId, CreateDate )
                VALUES
                    ( @Pk, @Barcode, @ProductId, @OperatorNo, '', @UserId, @OutRefCreateDate );
                SET @TargetPKId = @Pk;

                UPDATE dbo.AccessoryInRefrigerator
                SET IsOut = 1
                WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0;
            END
            ELSE
            BEGIN
                SET @TargetTable = 'AccessoryStir';

                SET @Pk = dbo.Fn_GetObjectPKId(12, 'AccessoryStir', NEXT VALUE FOR dbo.AccessoryStir_PK);
                -- WorkcenterId / ResourceId 留空（设备报文没有 MES 线体主键）
                INSERT INTO dbo.AccessoryStir
                    ( AccessoryStirId, AccessoryBarcodeScan, ProductId, WorkcenterId, ScanOperator,
                      ResourceId, BottleIsReturn, UserId, CreateDate, MixSpeed )
                VALUES
                    ( @Pk, @Barcode, @ProductId, '', @OperatorNo, '', 0, @UserId, GETDATE(), @MixSpeed );
                SET @TargetPKId = @Pk;
            END;
        END;

        /* =========================================================
           6. 统一出口
           ========================================================= */
        IF @ErrCode IS NOT NULL
        BEGIN
            SELECT @ErrText = CASE WHEN @Lang = '1' THEN MsgEn ELSE MsgZh END
            FROM dbo.SolderDeviceErrorCode WHERE Code = @ErrCode;

            SET @ErrText = REPLACE(ISNULL(@ErrText, N'未知错误'), N'{0}',
                                   CASE WHEN @ErrCode = N'SOLDER_05'
                                        THEN ISNULL(NULLIF(@ActionRaw, ''), @ActionKey)
                                        ELSE @Barcode END);
            SET @Message = @ErrCode + N'|' + @ErrText;

            IF @HasLogRow = 1
                UPDATE dbo.SolderDeviceApiLog
                SET IsSuccess = 0, ErrorCode = @ErrCode, Message = @Message
                WHERE LogId = @LogId;

            SET @I_ReturnMessage = N'ServerMessage:' + @Message;

            RETURN -1;
        END;

        /* ---------- 幂等命中：成功返回，不重复写 ---------- */
        IF @IsIdempotent = 1
        BEGIN
            IF @Lang = '1'
            BEGIN
                IF @IsFridgeIn = 1
                    SET @Message = N'Solder paste barcode [' + @Barcode + N'] is already in the refrigerator, no need to repeat!';
                ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                    SET @Message = N'Solder paste barcode [' + @Barcode + N'] is already out of the refrigerator, no need to repeat!';
                ELSE
                    SET @Message = N'Solder paste barcode [' + @Barcode + N'] is already stirred, no need to repeat!';
            END
            ELSE
            BEGIN
                IF @IsFridgeIn = 1
                    SET @Message = N'谢谢！扫描的辅料条码：' + @Barcode + N' 已经入冰箱，无需重复入冰箱！';
                ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                    SET @Message = N'谢谢！扫描的辅料条码：' + @Barcode + N' 已经出冰箱，无需重复出冰箱！';
                ELSE
                    SET @Message = N'谢谢！扫描的辅料条码：' + @Barcode + N' 已经搅拌，无需重复搅拌！';
            END;

            -- 回流：把设备报文带的回流超时设定记进消息与留痕（只记录，不校验）
            IF @ActionKey = 'REFLOWSOLDER' AND ISNULL(@ReflowTimeoutStr, '') <> ''
                SET @Message = @Message + N'（回流超时设定 ' + @ReflowTimeoutStr + N' 小时）';

            IF @HasLogRow = 1
                UPDATE dbo.SolderDeviceApiLog
                SET IsSuccess = 1, ErrorCode = N'SOLDER_01', Message = @Message
                WHERE LogId = @LogId;

            SET @I_ReturnMessage = N'ServerMessage:SOLDER_01|' + @Message;

            RETURN 0;
        END;

        /* ---------- 成功出口 ---------- */
        IF @Lang = '1'
        BEGIN
            IF @IsThmMonitor = 1
                SET @Message = N'Solder paste tower temperature and humidity recorded successfully!';
            ELSE IF @IsFridgeIn = 1
            BEGIN
                IF @IsReIn = 1
                    SET @Message = N'Solder paste barcode [' + @Barcode + N'] put into the refrigerator again successfully!';
                ELSE
                    SET @Message = N'Solder paste barcode [' + @Barcode + N'] put into the refrigerator successfully!';
            END
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                SET @Message = N'Solder paste barcode [' + @Barcode + N'] taken out of the refrigerator successfully!';
            ELSE
                SET @Message = N'Solder paste barcode [' + @Barcode + N'] stirred successfully!';
        END
        ELSE
        BEGIN
            IF @IsThmMonitor = 1
                SET @Message = N'谢谢！锡膏塔温湿度记录成功';
            ELSE IF @IsFridgeIn = 1
            BEGIN
                IF @IsReIn = 1
                    SET @Message = N'扫描的辅料条码：' + @Barcode + N' 成功再次入冰箱 !!!';
                ELSE
                    SET @Message = N'谢谢！扫描的辅料条码：' + @Barcode + N' 成功入冰箱';
            END
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                SET @Message = N'谢谢！扫描的辅料条码：' + @Barcode + N' 成功出冰箱';
            ELSE
                SET @Message = N'谢谢！扫描的辅料条码：' + @Barcode + N' 成功搅拌';
        END;

        -- 回流：把设备报文带的回流超时设定记进消息与留痕（只记录，不校验）
        IF @ActionKey = 'REFLOWSOLDER' AND ISNULL(@ReflowTimeoutStr, '') <> ''
            SET @Message = @Message + N'（回流超时设定 ' + @ReflowTimeoutStr + N' 小时）';

        IF @HasLogRow = 1
        BEGIN
            UPDATE dbo.SolderDeviceApiLog
            SET IsSuccess = 1, ErrorCode = NULL, Message = @Message,
                TargetTable = @TargetTable, TargetPKId = @TargetPKId
            WHERE LogId = @LogId;
        END;

        SET @I_ReturnMessage = N'ServerMessage:SOLDER_00|' + @Message;

        RETURN 0;

    END TRY
    BEGIN CATCH

        SET @ErrNum = ERROR_NUMBER();
        SET @ErrLine = ERROR_LINE();
        SET @ErrMsg = ERROR_MESSAGE();

        -- 内部日志：细节只进内部表，不回吐给设备
        BEGIN TRY
            INSERT INTO dbo.SqlProcedureIssueLog
                ( ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId )
            VALUES
                ( 'API_UploadSolderData', N'SQL_EXCEPTION', N'CATCH', N'锡膏设备事件上报落库异常',
                  @ErrNum, @ErrLine, @ErrMsg, '' );
        END TRY
        BEGIN CATCH
            -- 日志表不可用：静默跳过，不影响对外返回
        END CATCH;

        BEGIN TRY
            IF @HasLogRow = 1
                UPDATE dbo.SolderDeviceApiLog
                SET IsSuccess = 0, ErrorCode = N'SOLDER_19', Message = N'SOLDER_19|' + @ErrMsg
                WHERE LogId = @LogId;
        END TRY
        BEGIN CATCH
            -- 日志表不可用：静默跳过，不影响对外返回
        END CATCH;

        SET @I_ReturnMessage = N'ServerMessage:SOLDER_19|服务器内部错误，请联系管理员！';

        RETURN -1;

    END CATCH;

END;