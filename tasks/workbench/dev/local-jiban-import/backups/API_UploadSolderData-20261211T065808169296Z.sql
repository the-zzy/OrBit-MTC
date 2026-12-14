CREATE PROCEDURE [dbo].[API_UploadSolderData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @InputParParameter NVARCHAR(MAX) = ''  --传入的整包 JSON 报文
AS
BEGIN

    SET NOCOUNT ON;

    -- ---------- 变量（必须在 BEGIN TRY 之前声明，CATCH 里也要用）----------
    DECLARE @ActionKey NVARCHAR(50) = '';       -- 归一化动作：FREEZERSOLDER / DEFROSTERSOLDER / MIXERSOLDER
    DECLARE @ActionRaw NVARCHAR(50) = '';       -- 报文里的原始 action
    DECLARE @PluginCommand NVARCHAR(10) = '';   -- 对应人工插件：AIFT / AORT / AGUA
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
    DECLARE @ProductionDateCode NVARCHAR(50) = '';
    DECLARE @WorkcenterId CHAR(12) = '';
    DECLARE @ResourceId CHAR(12) = '';
    DECLARE @DeviceUserId CHAR(12) = '';        -- 设备系统账号（登录用户位），取自工位映射表
    DECLARE @OutTime DATETIME = NULL;
    DECLARE @ThawingMinutes INT = 0;
    DECLARE @ProductName NVARCHAR(200) = '';
    DECLARE @WindowSeconds INT = 300;           -- 同条码同动作的重传判定窗口（秒）
    DECLARE @EnforceThawing BIT = 0;             -- 搅拌是否强制 4 小时解冻规则
    DECLARE @AutoCreateIn BIT = 1;               -- 出冰箱时若无入冰箱记录是否自动补记
    DECLARE @ExistingPolicy NVARCHAR(20) = 'ERROR'; -- 与人工既有记录冲突时的口径：ERROR / SUCCESS
    DECLARE @IdemKey NVARCHAR(200) = NULL;      -- 幂等键 action|sn|requestTime
    DECLARE @LogId CHAR(12) = '';
    DECLARE @TargetTable NVARCHAR(100) = '';
    DECLARE @TargetPKId CHAR(12) = '';
    DECLARE @ErrCode NVARCHAR(20) = NULL;
    DECLARE @ErrText NVARCHAR(500) = '';
    DECLARE @WarnText NVARCHAR(300) = '';
    DECLARE @WarnText2 NVARCHAR(300) = '';
    DECLARE @Message NVARCHAR(1000) = '';
    DECLARE @HasLogRow BIT = 0;
    DECLARE @AlreadyDone BIT = 0;               -- 该动作在 MES 里已存在（幂等命中，不重复落库）
    DECLARE @Pk CHAR(12) = '';
    DECLARE @ErrNum INT = 0;
    DECLARE @ErrLine INT = 0;
    DECLARE @ErrMsg NVARCHAR(4000) = '';

    BEGIN TRY

        /* =========================================================
           1. 参数与报文校验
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
           2. 字段解析（只在报文合法时做）
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            SELECT @ActionRaw = ISNULL(JSON_VALUE(@InputParParameter, '$.action'), '');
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

            -- 语言：报文 language=1 用英文，其余用中文
            IF ISNULL(JSON_VALUE(@InputParParameter, '$.language'), '') = '1'
                SET @Lang = '1'
            ELSE
                SET @Lang = '2';

            -- 事件时间：ISO 串；为空或 '0' 时兜底用服务器时间
            IF ISNULL(@RequestTimeStr, '') <> '' AND ISNULL(@RequestTimeStr, '') <> '0'
            BEGIN
                SET @EventTime = TRY_CONVERT(DATETIME, @RequestTimeStr, 126);
                IF @EventTime IS NULL
                    SET @EventTime = TRY_CONVERT(DATETIME, @RequestTimeStr, 120);
            END;
            IF @EventTime IS NULL
                SET @EventTime = GETDATE();

            -- 动作归一化（兼容大写）
            SET @ActionKey = UPPER(LTRIM(RTRIM(ISNULL(@ActionRaw, ''))));
            IF @ActionKey = 'FREEZER'
                SET @ActionKey = 'FREEZERSOLDER';
            IF @ActionKey = 'DEFROSTER'
                SET @ActionKey = 'DEFROSTERSOLDER';
            IF @ActionKey = 'MIXER'
                SET @ActionKey = 'MIXERSOLDER';

            -- 对应的人工插件命令（留痕用）
            IF @ActionKey = 'FREEZERSOLDER'
                SET @PluginCommand = 'AIFT';
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                SET @PluginCommand = 'AORT';
            ELSE IF @ActionKey = 'MIXERSOLDER'
                SET @PluginCommand = 'AGUA';

            -- 幂等键：有事件时间才建唯一键，否则走时间窗兜底
            IF ISNULL(@RequestTimeStr, '') <> '' AND ISNULL(@RequestTimeStr, '') <> '0'
                SET @IdemKey = @ActionKey + N'|' + @Barcode + N'|' + CONVERT(NVARCHAR(19), @EventTime, 120);
        END;

        /* =========================================================
           3. 读配置（规则开关）
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            SELECT @WindowSeconds = ISNULL(CAST(ConfigValue AS INT), 300)
            FROM dbo.SolderDeviceConfig WHERE ConfigKey = N'DuplicateWindowSeconds';

            SELECT @EnforceThawing = ISNULL(CAST(ConfigValue AS BIT), 0)
            FROM dbo.SolderDeviceConfig WHERE ConfigKey = N'EnforceStirThawingRule';

            SELECT @AutoCreateIn = ISNULL(CAST(ConfigValue AS BIT), 1)
            FROM dbo.SolderDeviceConfig WHERE ConfigKey = N'AutoCreateInRefrigerator';

            SELECT @ExistingPolicy = ISNULL(ConfigValue, 'ERROR')
            FROM dbo.SolderDeviceConfig WHERE ConfigKey = N'ExistingActionPolicy';
        END;

        /* =========================================================
           4. 幂等：同键已成功 或 同条码同动作在时间窗内已成功 -> 直接返回成功
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            IF @IdemKey IS NOT NULL AND EXISTS (
                    SELECT 1 FROM dbo.SolderDeviceApiLog
                    WHERE IdempotencyKey = @IdemKey AND IsSuccess = 1)
                SET @ErrCode = N'SOLDER_01';

            IF @ErrCode IS NULL AND @Barcode <> '' AND EXISTS (
                    SELECT 1 FROM dbo.SolderDeviceApiLog
                    WHERE Action = @ActionKey
                      AND AccessoryBarcodeScan = @Barcode
                      AND IsSuccess = 1
                      AND CreateDate >= DATEADD(SECOND, -@WindowSeconds, GETDATE()))
                SET @ErrCode = N'SOLDER_01';
        END;

        /* =========================================================
           5. 落痕：先占位（唯一键挡住并发重复），业务结果最后回写
           ========================================================= */
        IF @ErrCode IS NULL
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
                IF ERROR_NUMBER() IN (2601, 2627)
                BEGIN
                    -- 并发同一报文：唯一键挡住了第二笔，按幂等命中处理
                    SET @ErrCode = N'SOLDER_01';
                    SET @HasLogRow = 0;
                    SET @LogId = '';
                END
                ELSE
                    THROW;
            END CATCH;
        END;

        /* =========================================================
           6. 业务校验与落库
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            -- 6.1 条码
            IF ISNULL(@Barcode, '') = ''
                SET @ErrCode = N'SOLDER_04';

            -- 6.2 动作
            IF @ErrCode IS NULL AND @ActionKey NOT IN ('FREEZERSOLDER', 'DEFROSTERSOLDER', 'MIXERSOLDER')
                SET @ErrCode = N'SOLDER_05';

            -- 6.3 员工号（人工链路的第一条规则：员工号必填且必须有效）
            IF @ErrCode IS NULL AND ISNULL(@OperatorNo, '') = ''
                SET @ErrCode = N'SOLDER_06';

            IF @ErrCode IS NULL AND NOT EXISTS (
                    SELECT 1 FROM dbo.PersonInfo
                    WHERE PersonNumber = @OperatorNo AND IsActivity = 1)
                SET @ErrCode = N'SOLDER_07';

            -- 6.4 料号（人工链路自己从 WW_RMInventory 反查，设备不用传）
            --     反查不到时：入冰箱按人工规则报错；出冰箱/搅拌按人工规则照写（ProductId 留空）
            IF @ErrCode IS NULL
            BEGIN
                SELECT TOP 1 @ProductId = ProductId, @ProductionDateCode = ProductionDateCode
                FROM dbo.WW_RMInventory
                WHERE LotSN = @Barcode;

                IF ISNULL(@ProductId, '') = ''
                BEGIN
                    IF @ActionKey = 'FREEZERSOLDER'
                        SET @ErrCode = N'SOLDER_16';
                    ELSE
                        SET @WarnText = N'条码在库存中未反查到料号，ProductId 留空（与人工链路一致）。';
                END;
            END;

            -- 6.5 工位 -> MES 线体 / 资源 / 设备系统账号
            IF @ErrCode IS NULL
            BEGIN
                SELECT TOP 1 @WorkcenterId = ISNULL(WorkcenterId, ''),
                                @ResourceId = ISNULL(ResourceId, ''),
                                @DeviceUserId = ISNULL(DeviceUserId, '')
                FROM dbo.SolderDeviceStationMap
                WHERE DeviceStation = @Station AND DeviceLocation = @Location AND IsActivity = 1;

                -- 没映射就退回操作员工号所属线体（搅拌要写 WorkcenterId，不留 NULL）
                IF ISNULL(@WorkcenterId, '') = ''
                    SELECT TOP 1 @WorkcenterId = ISNULL(WorkcenterId, '')
                    FROM dbo.PersonInfo
                    WHERE PersonNumber = @OperatorNo AND IsActivity = 1;
            END;

            /* ---------- 入冰箱 ---------- */
            IF @ErrCode IS NULL AND @ActionKey = 'FREEZERSOLDER'
            BEGIN
                -- 空瓶回收后不能再入冰箱
                IF EXISTS ( SELECT 1
                            FROM dbo.AccessoryPlantEmptyRecoveryBottle
                            WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
                    SET @ErrCode = N'SOLDER_17';
            END;

            /* ---------- 出冰箱 ---------- */
            IF @ErrCode IS NULL AND @ActionKey = 'DEFROSTERSOLDER'
            BEGIN
                -- 先判「已经出冰箱」：这一条是终态，已存在时不能再补入冰箱记录
                -- （否则会给已出冰箱的条码补一条 IsOut=0 的入冰箱记录，状态自相矛盾）
                IF EXISTS ( SELECT 1
                            FROM dbo.AccessoryOutRefrigerator
                            WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
                BEGIN
                    IF UPPER(@ExistingPolicy) = 'SUCCESS'
                    BEGIN
                        -- 口径：设备重复上报人工已完成的动作 -> 幂等成功，不重复落库
                        SET @AlreadyDone = 1;
                        SET @TargetTable = 'AccessoryOutRefrigerator';
                        SELECT TOP 1 @TargetPKId = AccessoryOutRefrigeratorId
                        FROM dbo.AccessoryOutRefrigerator
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0
                        ORDER BY CreateDate DESC;
                    END
                    ELSE
                        SET @ErrCode = N'SOLDER_09';
                END;

                -- 再判「必须有入冰箱记录」；设备链路常与人工入冰箱衔接，缺记录时按配置补记
                IF @ErrCode IS NULL AND @AlreadyDone = 0 AND NOT EXISTS ( SELECT 1
                                FROM dbo.AccessoryInRefrigerator
                                WHERE AccessoryBarcodeScan = @Barcode AND IsOut = 0 AND IsCancel = 0 )
                BEGIN
                    IF @AutoCreateIn = 1
                    BEGIN
                        -- 设备事件自洽：按报文事件时间补一条入冰箱记录
                        SET @Pk = dbo.Fn_GetObjectPKId(12, 'AccessoryInRefrigerator', NEXT VALUE FOR dbo.AccessoryInRefrigerator_PK);
                        INSERT INTO dbo.AccessoryInRefrigerator
                            ( AccessoryInRefrigeratorId, AccessoryBarcodeScan, ProductId, ScanOperator,
                              ResourceId, UserId, CreateDate )
                        VALUES
                            ( @Pk, @Barcode, @ProductId, @OperatorNo,
                              @ResourceId, @DeviceUserId, @EventTime );
                        SET @WarnText2 = N'设备事件无入冰箱记录，已按报文时间自动补记入冰箱。';
                    END
                    ELSE
                        SET @ErrCode = N'SOLDER_08';
                END;
            END;

            /* ---------- 搅拌 ---------- */
            IF @ErrCode IS NULL AND @ActionKey = 'MIXERSOLDER'
            BEGIN
                -- 人工规则：必须先出冰箱
                IF NOT EXISTS ( SELECT 1
                                FROM dbo.AccessoryOutRefrigerator
                                WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
                    SET @ErrCode = N'SOLDER_08';

                -- 人工规则：需要线别（设备无线体，映射表 + 操作员工号兜底，都拿不到才报错）
                IF @ErrCode IS NULL AND ISNULL(@WorkcenterId, '') = ''
                    SET @ErrCode = N'SOLDER_15';

                IF @ErrCode IS NULL
                BEGIN
                    SELECT TOP 1 @OutTime = CreateDate
                    FROM dbo.AccessoryOutRefrigerator
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0
                    ORDER BY CreateDate DESC;
                END;

                -- 人工规则：出冰箱未满 4 小时不允许搅拌；解冻时限 2880 分钟；产品解冻时间
                -- 设备实测 D->M 间隔 2~5 分钟，默认由配置关闭（见 SolderDeviceConfig.EnforceStirThawingRule）
                IF @ErrCode IS NULL AND @EnforceThawing = 1
                BEGIN
                    IF @OutTime IS NOT NULL AND @OutTime > DATEADD(HOUR, -4, GETDATE())
                        SET @ErrCode = N'SOLDER_11';

                    IF @ErrCode IS NULL AND @OutTime IS NOT NULL AND DATEDIFF(MINUTE, @OutTime, GETDATE()) > 2880
                        SET @ErrCode = N'SOLDER_12';

                    IF @ErrCode IS NULL
                    BEGIN
                        SELECT @ProductName = ISNULL(dbo.RemoveZero(ProductRoot.ProductName), '')
                        FROM dbo.Product
                        INNER JOIN dbo.ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
                        WHERE Product.ProductId = @ProductId;

                        SELECT TOP 1 @ThawingMinutes = ISNULL(TRY_CONVERT(INT, UserCodeDescription), 0)
                        FROM dbo.UserCode
                        WHERE ParentUserCodeId = 'URC1000000W9' AND UserCodeName LIKE N'%' + @ProductName + N'%';

                        IF @OutTime IS NOT NULL AND DATEDIFF(MINUTE, @OutTime, GETDATE()) < @ThawingMinutes * 60
                            SET @ErrCode = N'SOLDER_13';
                    END;
                END;

                -- 人工规则：线体有空瓶未回收不能领取新锡膏
                IF @ErrCode IS NULL AND EXISTS ( SELECT TOP 1
                                                  AccessoryBarcodeScan
                                                  FROM dbo.AccessoryGetUse
                                                  WHERE WorkcenterId = @WorkcenterId AND BottleIsReturn = 0 AND IsCancel = 0 )
                    AND NOT EXISTS ( SELECT 1
                                     FROM dbo.AccessoryPlantEmptyRecoveryBottle
                                     WHERE WorkcenterId = @WorkcenterId AND ReplaceNewFlag = 0 )
                    SET @ErrCode = N'SOLDER_14';

                -- 人工规则：不能重复搅拌
                IF @ErrCode IS NULL AND EXISTS ( SELECT 1
                                                FROM dbo.AccessoryStir
                                                WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
                BEGIN
                    IF UPPER(@ExistingPolicy) = 'SUCCESS'
                    BEGIN
                        SET @AlreadyDone = 1;
                        SET @TargetTable = 'AccessoryStir';
                        SELECT TOP 1 @TargetPKId = AccessoryStirId
                        FROM dbo.AccessoryStir
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0
                        ORDER BY CreateDate DESC;
                    END
                    ELSE
                        SET @ErrCode = N'SOLDER_10';
                END;
            END;

            /* ---------- 落库 ---------- */
            IF @ErrCode IS NULL AND @AlreadyDone = 0
            BEGIN
                IF @ActionKey = 'FREEZERSOLDER'
                BEGIN
                    SET @TargetTable = 'AccessoryInRefrigerator';

                    IF EXISTS ( SELECT 1
                                FROM dbo.AccessoryInRefrigerator
                                WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
                    BEGIN
                        -- 二次入冰箱：原出冰箱记录作废，入冰箱记录刷新时间
                        UPDATE dbo.AccessoryOutRefrigerator
                        SET IsCancel = 1, IsUsed = 1
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0;

                        UPDATE dbo.AccessoryInRefrigerator
                        SET CreateDate = @EventTime, IsOut = 0
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0;

                        SELECT TOP 1 @TargetPKId = AccessoryInRefrigeratorId
                        FROM dbo.AccessoryInRefrigerator
                        WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0
                        ORDER BY CreateDate DESC;
                    END
                    ELSE
                    BEGIN
                        SET @Pk = dbo.Fn_GetObjectPKId(12, 'AccessoryInRefrigerator', NEXT VALUE FOR dbo.AccessoryInRefrigerator_PK);
                        INSERT INTO dbo.AccessoryInRefrigerator
                            ( AccessoryInRefrigeratorId, AccessoryBarcodeScan, ProductId, ScanOperator,
                              ResourceId, UserId, CreateDate )
                        VALUES
                            ( @Pk, @Barcode, @ProductId, @OperatorNo,
                              @ResourceId, @DeviceUserId, @EventTime );
                        SET @TargetPKId = @Pk;
                    END;

                    -- 把解冻的失效掉
                    UPDATE dbo.AccessoryOutRefrigerator
                    SET IsUsed = 1
                    WHERE AccessoryBarcodeScan = @Barcode AND IsUsed = 0;
                END
                ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                BEGIN
                    SET @TargetTable = 'AccessoryOutRefrigerator';

                    SET @Pk = dbo.Fn_GetObjectPKId(12, 'AccessoryOutRefrigerator', NEXT VALUE FOR dbo.AccessoryOutRefrigerator_PK);
                    INSERT INTO dbo.AccessoryOutRefrigerator
                        ( AccessoryOutRefrigeratorId, AccessoryBarcodeScan, ProductId, ScanOperator,
                          ResourceId, UserId, CreateDate )
                    VALUES
                        ( @Pk, @Barcode, @ProductId, @OperatorNo,
                          @ResourceId, @DeviceUserId, @EventTime );
                    SET @TargetPKId = @Pk;

                    -- 出冰箱标识
                    UPDATE dbo.AccessoryInRefrigerator
                    SET IsOut = 1
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0;

                    -- 超六个月未使用：告警不阻断（与人工链路一致）
                    IF ISNULL(@ProductionDateCode, '') <> ''
                       AND @ProductionDateCode < dbo.ConvertWeek(CONVERT(VARCHAR(10), DATEADD(MONTH, -6, GETDATE()), 120))
                        SET @WarnText2 = N'锡膏已超过六个月未使用，请确认处理。';
                END
                ELSE IF @ActionKey = 'MIXERSOLDER'
                BEGIN
                    SET @TargetTable = 'AccessoryStir';

                    SET @Pk = dbo.Fn_GetObjectPKId(12, 'AccessoryStir', NEXT VALUE FOR dbo.AccessoryStir_PK);
                    INSERT INTO dbo.AccessoryStir
                        ( AccessoryStirId, AccessoryBarcodeScan, ProductId, WorkcenterId, ScanOperator,
                          ResourceId, BottleIsReturn, UserId, CreateDate )
                    VALUES
                        ( @Pk, @Barcode, @ProductId, @WorkcenterId, @OperatorNo,
                          @ResourceId, 0, @DeviceUserId, @EventTime );
                    SET @TargetPKId = @Pk;
                END;
            END;
        END;

        /* =========================================================
           7. 统一出口
           ========================================================= */
        IF @ErrCode IS NOT NULL
        BEGIN
            SELECT @ErrText = CASE WHEN @Lang = '1' THEN MsgEn ELSE MsgZh END
            FROM dbo.SolderDeviceErrorCode WHERE Code = @ErrCode;

            SET @ErrText = REPLACE(ISNULL(@ErrText, N'未知错误'), N'{0}', @Barcode);
            SET @Message = @ErrCode + N'|' + @ErrText;

            IF @HasLogRow = 1
            BEGIN
                UPDATE dbo.SolderDeviceApiLog
                SET IsSuccess = 0, ErrorCode = @ErrCode, Message = @Message
                WHERE LogId = @LogId;
            END
            ELSE
            BEGIN
                BEGIN TRY
                    SET @LogId = RIGHT('000000000000' + CONVERT(VARCHAR(20), NEXT VALUE FOR dbo.SolderDeviceApiLog_PK), 12);
                    INSERT INTO dbo.SolderDeviceApiLog
                        ( LogId, ProcName, Action, PluginCommand, AccessoryBarcodeScan, IdempotencyKey, EventTime, IsSuccess,
                          ErrorCode, Message, DeviceStation, DeviceLocation, DeviceStage, OperatorNo, RequestJson, CreateDate )
                    VALUES
                        ( @LogId, 'API_UploadSolderData', @ActionKey, @PluginCommand, @Barcode, NULL, @EventTime, 0,
                          @ErrCode, @Message, @Station, @Location, @Stage, @OperatorNo, @InputParParameter, GETDATE() );
                END TRY
                BEGIN CATCH
                    SET @LogId = '';
                END CATCH;
            END;

            SET @I_ReturnMessage = N'ServerMessage:' + @Message;

            -- 员工号类错误按人工链路返回 -2（客户端分支：-1=条码/业务错误，-2=员工号错误）
            IF @ErrCode IN (N'SOLDER_06', N'SOLDER_07')
                RETURN -2;

            RETURN -1;
        END;

        /* ---------- 成功出口 ---------- */
        IF @AlreadyDone = 1
        BEGIN
            -- 该动作在 MES 里已存在：幂等成功，不重复落库
            IF @Lang = '1'
                SET @Message = N'Solder paste barcode [' + @Barcode + N'] already exists in MES, no duplicate record was written!'
            ELSE
                SET @Message = N'锡膏条码[' + @Barcode + N']该动作在MES中已存在，本次未重复落库！';

            IF @HasLogRow = 1
            BEGIN
                UPDATE dbo.SolderDeviceApiLog
                SET IsSuccess = 1, ErrorCode = N'SOLDER_01', Message = @Message,
                    TargetTable = @TargetTable, TargetPKId = @TargetPKId
                WHERE LogId = @LogId;
            END;

            SET @I_ReturnMessage = N'ServerMessage:SOLDER_01|' + @Message;
            RETURN 0;
        END;

        IF @Lang = '1'
        BEGIN
            IF @ActionKey = 'FREEZERSOLDER'
                SET @Message = N'Solder paste barcode [' + @Barcode + N'] put into the refrigerator successfully!'
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                SET @Message = N'Solder paste barcode [' + @Barcode + N'] taken out of the refrigerator successfully!'
            ELSE
                SET @Message = N'Solder paste barcode [' + @Barcode + N'] stirred successfully!'
        END
        ELSE
        BEGIN
            IF @ActionKey = 'FREEZERSOLDER'
                SET @Message = N'锡膏条码[' + @Barcode + N']成功入冰箱！'
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                SET @Message = N'锡膏条码[' + @Barcode + N']成功出冰箱！'
            ELSE
                SET @Message = N'锡膏条码[' + @Barcode + N']成功搅拌！'
        END;

        IF ISNULL(@WarnText, '') <> ''
            SET @Message = @Message + N' 警告：' + @WarnText;
        IF ISNULL(@WarnText2, '') <> ''
            SET @Message = @Message + N' 警告：' + @WarnText2;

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
            SET @LogId = @LogId;
        END CATCH;

        BEGIN TRY
            IF @HasLogRow = 1
                UPDATE dbo.SolderDeviceApiLog
                SET IsSuccess = 0, ErrorCode = N'SOLDER_19', Message = N'SOLDER_19|' + @ErrMsg
                WHERE LogId = @LogId;
        END TRY
        BEGIN CATCH
            SET @LogId = @LogId;
        END CATCH;

        -- 对外只回错误码 + 泛化文案
        SET @I_ReturnMessage = N'ServerMessage:SOLDER_19|服务器内部错误，请联系管理员！';

        RETURN -1;

    END CATCH;

END;
