-- =============================================
-- Description:	SMT 套料检查 —— 按班汇总推送（企业微信群机器人）
-- Remark:		两种触发方式：
--                1) 自动：PDA_SMTKittingAudit 在新班次第一次作业时调用（不传日期 = 推上一班）
--                2) 手动：报表「SMTKittingAuditReport」的「按班推送」按钮（传日期范围）
--				推送通道复用 dbo.API_SendWXGroupMsg（企业微信群机器人）。
--				开关与参数全部走 SysParameter：
--				    SMTKittingPushEnabled   1=启用（默认 0）
--				    SMTKittingPushWXKey     群机器人 Key（待客户给）
--				    SMTKittingPushWorkCodes @的工号，逗号分隔
--				防重复推送：在 SMTKittingReleaseLog 写一条 ConfirmSource='SYS_PUSH' 的标记行。
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingShiftPushDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingShiftPushDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingShiftPushDoMethod]
    @I_Sender NVARCHAR(200) = '' ,
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT ,
    @I_LanguageId CHAR(1) = '1' ,
    @I_PlugInCommand VARCHAR(5) = '' ,
    @I_OrBitUserId CHAR(12) = '' ,
    @I_OrBitUserName NVARCHAR(100) = '' ,
    @I_ResourceId CHAR(12) = '' ,
    @I_ResourceName NVARCHAR(100) = '' ,
    @I_PKid CHAR(12) = '' ,
    @I_ParentPKId CHAR(12) = '' ,
    @I_Parameter NVARCHAR(100) = '' ,
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @BeginDate DATETIME = '' ,                    --班次日期 起（留空 = 自动推上一班）
    @EndDate DATETIME = '' ,                      --班次日期 止（留空 = 与 @BeginDate 同一天）
    @ShiftCode VARCHAR(4) = '' ,                  --班次，空=该日期上出现过的全部班次
    @DryRun BIT = 0                              --1=只生成内容不真发
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        ------------------------------------------------------------
        -- 1. 开关与通道参数
        ------------------------------------------------------------
        DECLARE @Enabled VARCHAR(10) = ISNULL(( SELECT TOP 1 P.ParameterValue
                                                 FROM   dbo.SysParameter P WITH ( NOLOCK )
                                                 WHERE  P.ParameterName = 'SMTKittingPushEnabled' ), '0');
        DECLARE @WXKey VARCHAR(200) = ISNULL(( SELECT TOP 1 P.ParameterValue
                                                FROM   dbo.SysParameter P WITH ( NOLOCK )
                                                WHERE  P.ParameterName = 'SMTKittingPushWXKey' ), '');
        DECLARE @WorkCodes VARCHAR(500) = ISNULL(( SELECT TOP 1 P.ParameterValue
                                                    FROM   dbo.SysParameter P WITH ( NOLOCK )
                                                    WHERE  P.ParameterName = 'SMTKittingPushWorkCodes' ), '');

        IF @DryRun = 0 AND @Enabled <> '1'
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:按班推送未启用（SMTKittingPushEnabled<>1）。';
            RETURN -1;
        END;

        IF @DryRun = 0 AND ISNULL(@WXKey, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未配置企业微信群机器人 Key（SMTKittingPushWXKey），本次不推送。';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 2. 确定要推的班次
        ------------------------------------------------------------
        IF OBJECT_ID(N'tempdb..#ShiftList') IS NOT NULL DROP TABLE #ShiftList;

        CREATE TABLE #ShiftList
        (
            Seq        INT IDENTITY(1, 1),
            ShiftDate  DATE NOT NULL,
            ShiftCode  VARCHAR(4) NOT NULL
        );

        IF ISNULL(@BeginDate, '') = ''
        BEGIN
            -- 自动模式：推「刚刚结束的上一班」
            DECLARE @Now DATETIME = GETDATE();
            DECLARE @T0730 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '07:30:00');
            DECLARE @T1830 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '18:30:00');
            DECLARE @LastReset DATETIME;
            DECLARE @PrevShiftDate DATE;
            DECLARE @PrevShiftCode VARCHAR(4);

            IF @Now >= @T1830
            BEGIN
                SET @LastReset = @T1830;
                SET @PrevShiftDate = CAST(@LastReset AS DATE);
                SET @PrevShiftCode = 'D';
            END
            ELSE IF @Now >= @T0730
            BEGIN
                SET @LastReset = @T0730;
                SET @PrevShiftDate = DATEADD(DAY, -1, CAST(@LastReset AS DATE));
                SET @PrevShiftCode = 'N';
            END
            ELSE
            BEGIN
                SET @LastReset = DATEADD(DAY, -1, @T1830);
                SET @PrevShiftDate = CAST(@LastReset AS DATE);
                SET @PrevShiftCode = 'D';
            END;

            INSERT INTO #ShiftList (ShiftDate, ShiftCode) VALUES (@PrevShiftDate, @PrevShiftCode);
        END
        ELSE
        BEGIN
            DECLARE @FromDate DATE = CAST(@BeginDate AS DATE);
            DECLARE @ToDate DATE = CASE WHEN ISNULL(@EndDate, '') = '' THEN @FromDate ELSE CAST(@EndDate AS DATE) END;

            IF @FromDate > @ToDate
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:开始日期不能晚于结束日期!';
                RETURN -1;
            END;

            IF DATEDIFF(DAY, @FromDate, @ToDate) > 30
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:一次最多推送 31 天，请缩小日期范围!';
                RETURN -1;
            END;

            INSERT INTO #ShiftList (ShiftDate, ShiftCode)
            SELECT DISTINCT L.ShiftDate, L.ShiftCode
            FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
            WHERE   L.ShiftDate >= @FromDate
            AND     L.ShiftDate <= @ToDate
            AND     L.ConfirmSource <> 'SYS_PUSH'
            AND     ( @ShiftCode = '' OR L.ShiftCode = @ShiftCode )
            ORDER BY L.ShiftDate DESC, L.ShiftCode DESC;
        END;

        IF NOT EXISTS ( SELECT 1 FROM #ShiftList )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:所选范围内没有可推送的班次。';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 3. 逐班组装内容并推送
        ------------------------------------------------------------
        IF OBJECT_ID(N'tempdb..#PushResult') IS NOT NULL DROP TABLE #PushResult;

        CREATE TABLE #PushResult
        (
            ShiftDate  DATE NOT NULL,
            ShiftCode  VARCHAR(4) NOT NULL,
            Result     NVARCHAR(50) NOT NULL,
            Content    NVARCHAR(MAX) NULL,
            Message    NVARCHAR(500) NULL
        );

        DECLARE @Seq INT = 1;
        DECLARE @MaxSeq INT = ( SELECT ISNULL(MAX(Seq), 0) FROM #ShiftList );
        DECLARE @CurDate DATE;
        DECLARE @CurCode VARCHAR(4);

        WHILE @Seq <= @MaxSeq
        BEGIN
            SET @CurDate = NULL;
            SET @CurCode = NULL;

            SELECT @CurDate = ShiftDate, @CurCode = ShiftCode
            FROM    #ShiftList
            WHERE   Seq = @Seq;

            -- 已推过就跳过
            IF EXISTS ( SELECT 1
                        FROM   dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
                        WHERE  L.ConfirmSource = 'SYS_PUSH'
                        AND    L.ShiftDate = @CurDate
                        AND    L.ShiftCode = @CurCode )
            BEGIN
                INSERT INTO #PushResult (ShiftDate, ShiftCode, Result, Content, Message)
                VALUES (@CurDate, @CurCode, N'已推送过', NULL, N'该班次已推送，跳过。');
            END
            ELSE
            BEGIN
                DECLARE @MachineCount INT = 0;
                DECLARE @NGCount INT = 0;
                DECLARE @OpenNGCount INT = 0;
                DECLARE @AbnormalTotal INT = 0;
                DECLARE @Content NVARCHAR(MAX) = '';

                SELECT  @MachineCount = ISNULL(COUNT(DISTINCT CASE WHEN L.ConfirmSource = 'EMP' THEN L.MachineNumber END), 0),
                        @NGCount = ISNULL(SUM(CASE WHEN L.ResultStatus = 1 THEN 1 ELSE 0 END), 0),
                        @OpenNGCount = ISNULL(SUM(CASE WHEN L.ResultStatus = 1 AND L.ClosureStatus = 1 THEN 1 ELSE 0 END), 0),
                        @AbnormalTotal = ISNULL(SUM(CASE WHEN L.ResultStatus = 1 THEN L.AbnormalCount ELSE 0 END), 0)
                FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
                WHERE   L.ShiftDate = @CurDate
                AND     L.ShiftCode = @CurCode
                AND     L.ConfirmSource <> 'SYS_PUSH';

                SET @Content = N'【SMT套料检查】' + CONVERT(VARCHAR(10), @CurDate, 120) + N' '
                            + CASE @CurCode WHEN 'D' THEN N'D班(07:30-18:30)' WHEN 'N' THEN N'N班(18:30-次日07:30)' ELSE @CurCode END
                            + N' 汇总' + CHAR(10)
                            + N'扫描机台 ' + CAST(@MachineCount AS NVARCHAR(10)) + N' 台，NG ' + CAST(@NGCount AS NVARCHAR(10))
                            + N' 次，未闭环 ' + CAST(@OpenNGCount AS NVARCHAR(10)) + N' 项，异常合计 ' + CAST(@AbnormalTotal AS NVARCHAR(10)) + N' 处';

                -- 未闭环明细（最多 20 条）
                IF @OpenNGCount > 0
                BEGIN
                    SET @Content = @Content + CHAR(10) + N'未闭环明细：';

                    IF OBJECT_ID(N'tempdb..#NGDetail') IS NOT NULL DROP TABLE #NGDetail;

                    CREATE TABLE #NGDetail
                    (
                        Seq            INT IDENTITY(1, 1),
                        MachineNumber  NVARCHAR(50) NOT NULL,
                        Side           NVARCHAR(10) NOT NULL,
                        MOName         NVARCHAR(50) NOT NULL,
                        AbnormalCount  INT NOT NULL,
                        ConfirmTime    DATETIME NOT NULL
                    );

                    INSERT INTO #NGDetail (MachineNumber, Side, MOName, AbnormalCount, ConfirmTime)
                    SELECT  L.MachineNumber,
                            L.Side,
                            ISNULL(M.MOName, L.MOId),
                            L.AbnormalCount,
                            L.ConfirmTime
                    FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
                    LEFT JOIN dbo.MO M WITH ( NOLOCK ) ON M.MOId = L.MOId
                    WHERE   L.ShiftDate = @CurDate
                    AND     L.ShiftCode = @CurCode
                    AND     L.ConfirmSource = 'EMP'
                    AND     L.ResultStatus = 1
                    AND     L.ClosureStatus = 1
                    ORDER BY L.ConfirmTime;

                    DECLARE @DetailSeq INT = 1;
                    DECLARE @DetailMax INT = ( SELECT ISNULL(MAX(Seq), 0) FROM #NGDetail );
                    DECLARE @Detail NVARCHAR(MAX) = '';

                    WHILE @DetailSeq <= @DetailMax AND @DetailSeq <= 20
                    BEGIN
                        SELECT @Detail = @Detail
                               + CHAR(10)
                               + CAST(@DetailSeq AS NVARCHAR(10)) + N'. '
                               + ISNULL(D.MachineNumber, '') + N' ' + ISNULL(D.Side, '') + N'面 工单'
                               + ISNULL(D.MOName, '') + N' 异常' + CAST(D.AbnormalCount AS NVARCHAR(10)) + N'处 首次NG '
                               + CONVERT(VARCHAR(16), D.ConfirmTime, 120)
                               + N' 已等待' + CAST(DATEDIFF(MINUTE, D.ConfirmTime, GETDATE()) AS NVARCHAR(10)) + N'分钟'
                        FROM    #NGDetail D
                        WHERE   D.Seq = @DetailSeq;

                        SET @DetailSeq = @DetailSeq + 1;
                    END;

                    SET @Content = @Content + ISNULL(@Detail, '');

                    DROP TABLE #NGDetail;
                END;

                IF @DryRun = 1
                BEGIN
                    INSERT INTO #PushResult (ShiftDate, ShiftCode, Result, Content, Message)
                    VALUES (@CurDate, @CurCode, N'演练', @Content, N'演练模式，未发送。');
                END
                ELSE
                BEGIN
                    DECLARE @SendMsg NVARCHAR(100) = '';
                    DECLARE @SendRet INT = 0;

                    EXEC @SendRet = dbo.API_SendWXGroupMsg
                            @Key = @WXKey,
                            @Msg = @Content,
                            @Workcode = @WorkCodes,
                            @Type = 'text',
                            @ReturnMessage = @SendMsg OUTPUT;

                    IF @SendRet = 0
                    BEGIN
                        -- 写标记行，防重复推送
                        INSERT INTO dbo.SMTKittingReleaseLog
                        (
                            MOId, MachineNumber, Side, SMTMountId, ShiftDate, ShiftCode, RoundNo,
                            ConfirmSource, ConfirmOperator, ConfirmTime, ResultStatus, StatusBeforeReset, ClosureStatus,
                            SlotTotal, SlotOK, SlotMiss, SlotMismatch, SlotReplace, SlotDataIssue, AbnormalCount,
                            DurationSec, Remark, CreateDate
                        )
                        VALUES
                        (
                            '', '', '', '', @CurDate, @CurCode, 0,
                            'SYS_PUSH', 'SYSTEM', GETDATE(), 0, 0, 0,
                            0, 0, 0, 0, 0, 0, 0,
                            0, N'按班推送', GETDATE()
                        );

                        INSERT INTO #PushResult (ShiftDate, ShiftCode, Result, Content, Message)
                        VALUES (@CurDate, @CurCode, N'已推送', @Content, @SendMsg);
                    END
                    ELSE
                    BEGIN
                        INSERT INTO #PushResult (ShiftDate, ShiftCode, Result, Content, Message)
                        VALUES (@CurDate, @CurCode, N'推送失败', @Content, @SendMsg);
                    END;
                END;
            END;

            SET @Seq = @Seq + 1;
        END;

        DROP TABLE #ShiftList;

        SELECT  CONVERT(VARCHAR(10), ShiftDate, 120) AS 班次日期,
                CASE ShiftCode
                    WHEN 'D' THEN N'D班(07:30-18:30)'
                    WHEN 'N' THEN N'N班(18:30-次日07:30)'
                    ELSE ShiftCode
                END                                    AS 班次,
                Result                                 AS 推送结果,
                Message                                AS 返回信息,
                Content                                AS 推送内容
        FROM    #PushResult
        ORDER BY ShiftDate DESC, ShiftCode DESC;

        DROP TABLE #PushResult;

        SET @I_ReturnMessage = N'ServerMessage:推送处理完成。';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
        (
            ProcName,
            IssueType,
            StepCode,
            Message,
            ErrNumber,
            ErrLine,
            ErrMessage,
            OrBitUserId
        )
        VALUES
        (
            'PDA_SMTKittingShiftPushDoMethod',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'SMT套料检查按班推送异常',
            @ErrNum,
            @ErrLine,
            @ErrMsg,
            @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
GO
