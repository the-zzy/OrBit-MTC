CREATE PROCEDURE [dbo].[API_GetSolderData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @InputParParameter NVARCHAR(MAX) = ''  --传入的整包 JSON 报文
AS
BEGIN

    SET NOCOUNT ON;
    -- 隔离级别：不再用 READ UNCOMMITTED，避免刚入库未提交的条码被判不存在

    DECLARE @LotSN NVARCHAR(100) = '';
    DECLARE @ActionRaw NVARCHAR(50) = '';
    DECLARE @Lang CHAR(1) = '2';
    DECLARE @LogId CHAR(12) = '';
    DECLARE @HasLogRow BIT = 0;
    DECLARE @ErrCode NVARCHAR(20) = NULL;
    DECLARE @ErrText NVARCHAR(500) = '';
    DECLARE @Message NVARCHAR(1000) = '';
    DECLARE @HitCount INT = 0;
    DECLARE @ErrNum INT = 0;
    DECLARE @ErrLine INT = 0;
    DECLARE @ErrMsg NVARCHAR(4000) = '';

    BEGIN TRY

        /* =========================================================
           1. 参数与报文校验
           ========================================================= */
        IF ISNULL(@InputParParameter, '') = ''
        BEGIN
            SET @ErrCode = N'SOLDER_02';
        END
        ELSE
        BEGIN
            -- 报文留档（xml_tmp 是现场排查样本的唯一来源，保持原样写入）
            INSERT INTO dbo.xml_tmp ( xmlcol, TriggerProcedure, CreateDate )
            VALUES  ( @InputParParameter, OBJECT_NAME(@@PROCID), GETDATE() );

            IF ISJSON(@InputParParameter) = 0
                SET @ErrCode = N'SOLDER_03';
        END;

        /* =========================================================
           2. 字段解析
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            IF ISNULL(JSON_VALUE(@InputParParameter, '$.language'), '') = '1'
                SET @Lang = '1'
            ELSE
                SET @Lang = '2';

            -- 事件类报文走错过程了（历史上 6 条 FREEZER 打到了本过程）
            SELECT @ActionRaw = ISNULL(JSON_VALUE(@InputParParameter, '$.action'), '');

            -- 条码三种位置都兼容：根级 LotSN / data.LotSN / data.sn
            SELECT @LotSN = ISNULL(JSON_VALUE(@InputParParameter, '$.LotSN'), '');
            IF ISNULL(@LotSN, '') = ''
                SELECT @LotSN = ISNULL(JSON_VALUE(@InputParParameter, '$.data.LotSN'), '');
            IF ISNULL(@LotSN, '') = ''
                SELECT @LotSN = ISNULL(JSON_VALUE(@InputParParameter, '$.data.sn'), '');
            IF ISNULL(@LotSN, '') = ''
                SELECT @LotSN = ISNULL(JSON_VALUE(@InputParParameter, '$.sn'), '');

            IF ISNULL(@LotSN, '') = ''
                SET @ErrCode = N'SOLDER_21';
            ELSE IF ISNULL(@ActionRaw, '') <> ''
                SET @ErrCode = N'SOLDER_23';
        END;

        /* =========================================================
           3. 落痕（失败留痕，成功也留一行便于设备侧对账）
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            BEGIN TRY
                SET @LogId = RIGHT('000000000000' + CONVERT(VARCHAR(20), NEXT VALUE FOR dbo.SolderDeviceApiLog_PK), 12);
                INSERT INTO dbo.SolderDeviceApiLog
                    ( LogId, ProcName, Action, AccessoryBarcodeScan, IdempotencyKey, EventTime, IsSuccess,
                      ErrorCode, Message, DeviceStation, DeviceLocation, DeviceStage, OperatorNo, RequestJson, CreateDate )
                VALUES
                    ( @LogId, 'API_GetSolderData', N'GET', @LotSN, NULL, GETDATE(), 0,
                      NULL, NULL, '', '', '', '', @InputParParameter, GETDATE() );
                SET @HasLogRow = 1;
            END TRY
            BEGIN CATCH
                SET @LogId = '';
            END CATCH;
        END;

        /* =========================================================
           4. 取数（校验表 = 取数表）
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            SELECT TOP 1
                    a.LotSN, b.prdname AS ProductName, a.ProductionDateCode, a.ProductionLotNO
            FROM    dbo.VendorDeliveryItemLot a
            LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
            WHERE   a.LotSN = @LotSN
            ORDER BY a.VendorDeliveryItemLotId;

            SET @HitCount = @@ROWCOUNT;

            -- 供应商送货明细没有，退回原料库存口径
            IF @HitCount = 0
            BEGIN
                SELECT TOP 1
                        a.LotSN, b.prdname AS ProductName, a.ProductionDateCode, a.ProductionLotNO
                FROM    dbo.WW_RMInventory a
                LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
                WHERE   a.LotSN = @LotSN;

                SET @HitCount = @@ROWCOUNT;
            END;

            IF @HitCount = 0
                SET @ErrCode = N'SOLDER_20';
        END;

        /* =========================================================
           5. 统一出口
           ========================================================= */
        IF @ErrCode IS NOT NULL
        BEGIN
            SELECT @ErrText = CASE WHEN @Lang = '1' THEN MsgEn ELSE MsgZh END
            FROM dbo.SolderDeviceErrorCode WHERE Code = @ErrCode;

            SET @ErrText = REPLACE(ISNULL(@ErrText, N'未知错误'), N'{0}', @LotSN);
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
                        ( LogId, ProcName, Action, AccessoryBarcodeScan, IdempotencyKey, EventTime, IsSuccess,
                          ErrorCode, Message, DeviceStation, DeviceLocation, DeviceStage, OperatorNo, RequestJson, CreateDate )
                    VALUES
                        ( @LogId, 'API_GetSolderData', N'GET', @LotSN, NULL, GETDATE(), 0,
                          @ErrCode, @Message, '', '', '', '', @InputParParameter, GETDATE() );
                END TRY
                BEGIN CATCH
                    SET @LogId = '';
                END CATCH;
            END;

            SET @I_ReturnMessage = N'ServerMessage:' + @Message;
            RETURN -1;
        END;

        /* ---------- 成功出口 ---------- */
        IF @Lang = '1'
            SET @Message = N'Solder paste information retrieved successfully!'
        ELSE
            SET @Message = N'锡膏信息获取成功！';

        IF @HasLogRow = 1
        BEGIN
            UPDATE dbo.SolderDeviceApiLog
            SET IsSuccess = 1, ErrorCode = NULL, Message = @Message
            WHERE LogId = @LogId;
        END;

        SET @I_ReturnMessage = N'ServerMessage:SOLDER_00|' + @Message;

        RETURN 0;

    END TRY
    BEGIN CATCH

        SET @ErrNum = ERROR_NUMBER();
        SET @ErrLine = ERROR_LINE();
        SET @ErrMsg = ERROR_MESSAGE();

        BEGIN TRY
            INSERT INTO dbo.SqlProcedureIssueLog
                ( ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId )
            VALUES
                ( 'API_GetSolderData', N'SQL_EXCEPTION', N'CATCH', N'锡膏批号信息查询异常',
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
