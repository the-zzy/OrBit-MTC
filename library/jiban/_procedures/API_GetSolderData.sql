-- =============================================
-- API_GetSolderData 部署脚本（2026-12-11 Rev10）
-- Rev10：完整原始报文必留痕 —— 非 JSON 时不做 JSON_VALUE 解析（避免抛错），原始报文始终写入留痕
-- Rev8：新增领用卡控 —— 已领用且未退回的条码返回 SOLDER_26（与上报入库同口径）
-- Rev7：取数改查原料库存 WW_RMInventory（不再查 VendorDeliveryItemLot，不回退）
-- Rev5：新增入库资格卡控 —— 已空瓶回收（车间/仓库）的条码返回 SOLDER_24，不再返回数据
--       （与入库过程 Txn_AccessoryInRefrigeratorDoMethod「已经空瓶回收,不能再次入冰箱」同口径）
-- 库内已存在时只做 ALTER
-- 回滚脚本：API_GetSolderData.rollback.sql
-- =============================================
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
           2. 字段解析（尽力解析：参数为空或非 JSON 时各字段为空，不报错）
           ========================================================= */
        IF ISNULL(@InputParParameter, '') <> '' AND ISJSON(@InputParParameter) = 1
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
        END;

        /* =========================================================
           3. 留痕（每次调用都留一行：参数为空 / 非 JSON / 缺条码 / 事件打错过程 也要能查到）
           ========================================================= */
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
                SET @HasLogRow = 0;
            END CATCH;
        END;

        /* =========================================================
           3.1 条码与动作校验（放在留痕之后，保证这两类失败也有留痕）
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            IF ISNULL(@LotSN, '') = ''
                SET @ErrCode = N'SOLDER_21';
            ELSE IF ISNULL(@ActionRaw, '') <> ''
                SET @ErrCode = N'SOLDER_23';
        END;

        /* =========================================================
           3.5 入库资格卡控（与入库过程同口径：已空瓶回收的条码不能再入库）
               车间空瓶回收 AccessoryPlantEmptyRecoveryBottle + 仓库空瓶回收 AccessoryEmptyBottleRecovery
               任一存在 IsCancel = 0 的记录即判定为已回收（终态），直接报错
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            IF EXISTS ( SELECT 1 FROM dbo.AccessoryPlantEmptyRecoveryBottle
                        WHERE AccessoryBarcodeScan = @LotSN AND IsCancel = 0 )
               OR EXISTS ( SELECT 1 FROM dbo.AccessoryEmptyBottleRecovery
                        WHERE AccessoryBarcodeScan = @LotSN AND IsCancel = 0 )
                SET @ErrCode = N'SOLDER_24';
        END;

        /* =========================================================
           3.6 领用卡控（与上报入库同口径）：已领用且未退回的条码不能入库
               「已退回」= 有锡膏退回记录（AccessoryBackspace），或领用记录已标退瓶（BottleIsReturn = 1）
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            IF EXISTS ( SELECT 1 FROM dbo.AccessoryGetUse
                        WHERE AccessoryBarcodeScan = @LotSN AND IsCancel = 0 )
               AND NOT EXISTS ( SELECT 1 FROM dbo.AccessoryBackspace
                        WHERE AccessoryBarcodeScan = @LotSN AND IsCancel = 0 )
               AND NOT EXISTS ( SELECT 1 FROM dbo.AccessoryGetUse
                        WHERE AccessoryBarcodeScan = @LotSN AND IsCancel = 0 AND BottleIsReturn = 1 )
                SET @ErrCode = N'SOLDER_26';
        END;

        /* =========================================================
           4. 取数（只查原料库存 WW_RMInventory）
           ========================================================= */
        IF @ErrCode IS NULL
        BEGIN
            SELECT TOP 1
                    a.LotSN, b.prdname AS ProductName, a.ProductionDateCode, a.ProductionLotNO
            FROM    dbo.WW_RMInventory a
            LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
            WHERE   a.LotSN = @LotSN
            ORDER BY a.WWId;

            SET @HitCount = @@ROWCOUNT;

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
