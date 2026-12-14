CREATE PROCEDURE [dbo].[API_UploadSolderData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @InputParParameter NVARCHAR(MAX) = ''  --传入的整包 JSON 报文
AS
BEGIN

    SET NOCOUNT ON;

    -- ---------- 变量 ----------
    DECLARE @ActionKey NVARCHAR(50) = '';       -- FREEZERSOLDER / DEFROSTERSOLDER / MIXERSOLDER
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
    DECLARE @WorkcenterId CHAR(12) = '';
    DECLARE @ResourceId CHAR(12) = '';
    DECLARE @DeviceUserId CHAR(12) = '';        -- 设备系统账号，取自工位映射表
    DECLARE @IdemKey NVARCHAR(200) = NULL;      -- 幂等键 action|sn|requestTime
    DECLARE @LogId CHAR(12) = '';
    DECLARE @TargetTable NVARCHAR(100) = '';
    DECLARE @TargetPKId CHAR(12) = '';
    DECLARE @ErrCode NVARCHAR(20) = NULL;
    DECLARE @ErrText NVARCHAR(500) = '';
    DECLARE @Message NVARCHAR(1000) = '';
    DECLARE @HasLogRow BIT = 0;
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
           2. 解析
           ========================================================= */
        IF @ErrCode IS NULL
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

            -- 事件时间：报文时间优先，没有就用服务器时间（只作记录用，不参与任何判定）
            IF ISNULL(@RequestTimeStr, '') <> '' AND ISNULL(@RequestTimeStr, '') <> '0'
            BEGIN
                SET @EventTime = TRY_CONVERT(DATETIME, @RequestTimeStr, 126);
                IF @EventTime IS NULL
                    SET @EventTime = TRY_CONVERT(DATETIME, @RequestTimeStr, 120);
            END;
            IF @EventTime IS NULL
                SET @EventTime = GETDATE();

            -- 动作归一化（兼容大写）
            SET @ActionKey = UPPER(LTRIM(RTRIM(ISNULL(JSON_VALUE(@InputParParameter, '$.action'), ''))));
            IF @ActionKey = 'FREEZER'
                SET @ActionKey = 'FREEZERSOLDER';
            IF @ActionKey = 'DEFROSTER'
                SET @ActionKey = 'DEFROSTERSOLDER';
            IF @ActionKey = 'MIXER'
                SET @ActionKey = 'MIXERSOLDER';

            IF @ActionKey = 'FREEZERSOLDER'
                SET @PluginCommand = 'AIFT';
            ELSE IF @ActionKey = 'DEFROSTERSOLDER'
                SET @PluginCommand = 'AORT';
            ELSE IF @ActionKey = 'MIXERSOLDER'
                SET @PluginCommand = 'AGUA';

            -- 幂等键：有报文时间才建唯一键（没有时间的报文不做幂等判定）
            IF ISNULL(@RequestTimeStr, '') <> '' AND ISNULL(@RequestTimeStr, '') <> '0'
                SET @IdemKey = @ActionKey + N'|' + @Barcode + N'|' + CONVERT(NVARCHAR(19), @EventTime, 120);
        END;

        /* =========================================================
           3. 校验
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            IF ISNULL(@Barcode, '') = ''
                SET @ErrCode = N'SOLDER_04';

            IF @ErrCode IS NULL AND @ActionKey NOT IN ('FREEZERSOLDER', 'DEFROSTERSOLDER', 'MIXERSOLDER')
                SET @ErrCode = N'SOLDER_05';

            -- 员工号必填且有效（人工链路的第一条规则）
            IF @ErrCode IS NULL AND ISNULL(@OperatorNo, '') = ''
                SET @ErrCode = N'SOLDER_06';

            IF @ErrCode IS NULL AND NOT EXISTS (
                    SELECT 1 FROM dbo.PersonInfo
                    WHERE PersonNumber = @OperatorNo AND IsActivity = 1)
                SET @ErrCode = N'SOLDER_07';

            -- 料号：从库存反查（设备不用传）
            IF @ErrCode IS NULL
            BEGIN
                SELECT TOP 1 @ProductId = ProductId
                FROM dbo.WW_RMInventory
                WHERE LotSN = @Barcode;

                -- 入冰箱：查不到料号直接报错（与人工链路一致）
                -- 出冰箱 / 搅拌：照写，ProductId 留空（与人工链路一致）
                IF ISNULL(@ProductId, '') = '' AND @ActionKey = 'FREEZERSOLDER'
                    SET @ErrCode = N'SOLDER_16';
            END;

            -- 工位 -> MES 线体 / 资源 / 设备系统账号（映射不到就留空，不拦截）
            IF @ErrCode IS NULL
            BEGIN
                SELECT TOP 1 @WorkcenterId = ISNULL(WorkcenterId, ''),
                                @ResourceId = ISNULL(ResourceId, ''),
                                @DeviceUserId = ISNULL(DeviceUserId, '')
                FROM dbo.SolderDeviceStationMap
                WHERE DeviceStation = @Station AND DeviceLocation = @Location AND IsActivity = 1;
            END;

            -- 幂等：同一报文（action+条码+时间）已经成功处理过
            IF @ErrCode IS NULL AND @IdemKey IS NOT NULL AND EXISTS (
                    SELECT 1 FROM dbo.SolderDeviceApiLog
                    WHERE IdempotencyKey = @IdemKey AND IsSuccess = 1)
                SET @ErrCode = N'SOLDER_01';

            -- 状态唯一性：已出冰箱不能再出
            IF @ErrCode IS NULL AND @ActionKey = 'DEFROSTERSOLDER' AND EXISTS (
                    SELECT 1 FROM dbo.AccessoryOutRefrigerator
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0)
                SET @ErrCode = N'SOLDER_09';

            -- 状态唯一性：已搅拌不能再搅
            IF @ErrCode IS NULL AND @ActionKey = 'MIXERSOLDER' AND EXISTS (
                    SELECT 1 FROM dbo.AccessoryStir
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0)
                SET @ErrCode = N'SOLDER_10';

            -- 入冰箱前必须已有入冰箱记录（没有就报 SOLDER_08，由人工补记录）
            IF @ErrCode IS NULL AND @ActionKey = 'FREEZERSOLDER' AND EXISTS (
                    SELECT 1 FROM dbo.AccessoryPlantEmptyRecoveryBottle
                    WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0)
                SET @ErrCode = N'SOLDER_17';
        END;

        /* =========================================================
           4. 留痕占位（唯一键挡住并发重传）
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
                    SET @ErrCode = N'SOLDER_01';
                    SET @HasLogRow = 0;
                    SET @LogId = '';
                END
                ELSE
                    THROW;
            END CATCH;
        END;

        /* =========================================================
           5. 落库
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            IF @ActionKey = 'FREEZERSOLDER'
            BEGIN
                SET @TargetTable = 'AccessoryInRefrigerator';

                IF EXISTS ( SELECT 1
                            FROM dbo.AccessoryInRefrigerator
                            WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0 )
                BEGIN
                    -- 再次入冰箱：原出冰箱记录作废，入冰箱记录刷新时间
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

                UPDATE dbo.AccessoryInRefrigerator
                SET IsOut = 1
                WHERE AccessoryBarcodeScan = @Barcode AND IsCancel = 0;
            END
            ELSE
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

        /* =========================================================
           6. 统一出口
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
                          ErrorCode, Message, TargetTable, TargetPKId, DeviceStation, DeviceLocation, DeviceStage, OperatorNo, RequestJson, CreateDate )
                    VALUES
                        ( @LogId, 'API_UploadSolderData', @ActionKey, @PluginCommand, @Barcode, NULL, @EventTime, 0,
                          @ErrCode, @Message, NULL, NULL, @Station, @Location, @Stage, @OperatorNo, @InputParParameter, GETDATE() );
                END TRY
                BEGIN CATCH
                    SET @LogId = '';
                END CATCH;
            END;

            SET @I_ReturnMessage = N'ServerMessage:' + @Message;

            -- 员工号类错误与人工链路一致返回 -2（客户端分支：-1=条码/业务错，-2=员工号错）
            IF @ErrCode IN (N'SOLDER_06', N'SOLDER_07')
                RETURN -2;

            RETURN -1;
        END;

        /* ---------- 成功出口 ---------- */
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

        SET @I_ReturnMessage = N'ServerMessage:SOLDER_19|服务器内部错误，请联系管理员！';

        RETURN -1;

    END CATCH;

END;
