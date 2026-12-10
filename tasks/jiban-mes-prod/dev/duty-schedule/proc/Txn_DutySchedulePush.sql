-- 需求：值班/早班排班维护页
-- 过程：Txn_DutySchedulePush —— 把当月两张排班表推到企业微信群
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 参数来源（SysParameter，业务侧维护）：
--   DutySchedulePushEnabled  推送开关，1 = 启用（默认启用）
--   DutyScheduleWXKey        群机器人 Key（必填，未配置则拒绝推送并提示）
--   DutyScheduleWXMentions   需要 @ 的工号列表，逗号分隔（默认四人）
--
-- 业务参数：@DutyMonth  月份，格式 yyyy-MM

IF OBJECT_ID(N'dbo.Txn_DutySchedulePush', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Txn_DutySchedulePush AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[Txn_DutySchedulePush]
    @I_Sender             NVARCHAR(200) = '',
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId         CHAR(1) = '1',
    @I_PlugInCommand      VARCHAR(5) = '',
    @I_OrBitUserId        CHAR(12) = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12) = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKId               CHAR(12) = '',
    @I_SourcePKId         CHAR(12) = '',
    @I_ParentPKId         CHAR(12) = '',
    @I_Parameter          NVARCHAR(100) = '',

    @DutyMonth            NVARCHAR(10) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @MonthStart DATE = NULL;
        DECLARE @MonthEnd   DATE = NULL;

        /* 月份参数由客户端传入，格式可能是 yyyy-MM / yyyy-MM-dd / yyyy/MM/dd / 完整时间戳，
           统一解析成当月一号；解析不出就当月。 */
        DECLARE @RawMonth NVARCHAR(40) = LTRIM(RTRIM(ISNULL(@DutyMonth, N'')));
        DECLARE @ParsedDate DATE = NULL;

        IF @RawMonth <> N''
        BEGIN
            SET @ParsedDate = TRY_CONVERT(DATE, @RawMonth, 120);
            IF @ParsedDate IS NULL AND LEN(@RawMonth) >= 7
                SET @ParsedDate = TRY_CONVERT(DATE, SUBSTRING(@RawMonth, 1, 7) + '-01', 120);
            IF @ParsedDate IS NULL AND LEN(@RawMonth) >= 7
                SET @ParsedDate = TRY_CONVERT(DATE, SUBSTRING(@RawMonth, 1, 7) + '-01', 111);
            IF @ParsedDate IS NULL
                SET @ParsedDate = TRY_CONVERT(DATE, SUBSTRING(@RawMonth, 1, 7) + '-01', 112);
        END;

        IF @ParsedDate IS NOT NULL
            SET @MonthStart = DATEFROMPARTS(YEAR(@ParsedDate), MONTH(@ParsedDate), 1);

        IF @MonthStart IS NULL
            SET @MonthStart = DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1);

        SET @MonthEnd = DATEADD(MONTH, 1, @MonthStart);

        /* 开关 */
        DECLARE @Enabled NVARCHAR(50) = N'1';
        SELECT @Enabled = ISNULL(ParameterValue, N'1')
        FROM dbo.SysParameter WITH(NOLOCK)
        WHERE ParameterName = N'DutySchedulePushEnabled';

        IF LTRIM(RTRIM(ISNULL(@Enabled, N'1'))) <> N'1'
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:推送开关未启用（DutySchedulePushEnabled）';
            RETURN -1;
        END;

        /* 群机器人 Key */
        DECLARE @WXKey NVARCHAR(200) = N'';
        SELECT @WXKey = ISNULL(ParameterValue, N'')
        FROM dbo.SysParameter WITH(NOLOCK)
        WHERE ParameterName = N'DutyScheduleWXKey';

        IF LTRIM(RTRIM(@WXKey)) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未配置企业微信群机器人 Key（DutyScheduleWXKey）';
            RETURN -1;
        END;

        /* @ 的工号 */
        DECLARE @Mentions VARCHAR(500) = N'1003439,1003153,1003076,2061399';
        SELECT @Mentions = ISNULL(ParameterValue, @Mentions)
        FROM dbo.SysParameter WITH(NOLOCK)
        WHERE ParameterName = N'DutyScheduleWXMentions';

        /* ---------- 拼消息 ---------- */
        DECLARE @SatMsg NVARCHAR(MAX) = N'';
        DECLARE @SatCount INT = 0;

        SELECT @SatCount = COUNT(*)
        FROM dbo.SaturdayDutySchedule AS t WITH(NOLOCK)
        WHERE t.IsCancel = 0 AND t.DutyDate >= @MonthStart AND t.DutyDate < @MonthEnd;

        SELECT @SatMsg = ISNULL(@SatMsg, N'')
               + CONVERT(VARCHAR(10), t.DutyDate, 23) + N' 周六  '
               + RTRIM(t.EmployeeName) + N'（' + RTRIM(t.EmployeeNo) + N'）'
               + CASE WHEN LTRIM(RTRIM(t.Remark)) = N'' THEN N'' ELSE N'  ' + RTRIM(t.Remark) END
               + NCHAR(10)
        FROM dbo.SaturdayDutySchedule AS t WITH(NOLOCK)
        WHERE t.IsCancel = 0 AND t.DutyDate >= @MonthStart AND t.DutyDate < @MonthEnd
        ORDER BY t.DutyDate;

        DECLARE @EarlyMsg NVARCHAR(MAX) = N'';
        DECLARE @EarlyCount INT = 0;

        SELECT @EarlyCount = COUNT(*)
        FROM dbo.MonthlyEarlyShiftSchedule AS t WITH(NOLOCK)
        WHERE t.IsCancel = 0 AND t.ShiftDate >= @MonthStart AND t.ShiftDate < @MonthEnd;

        SELECT @EarlyMsg = ISNULL(@EarlyMsg, N'')
               + CONVERT(VARCHAR(10), t.ShiftDate, 23) + N'  '
               + RTRIM(t.ShiftName) + N'  '
               + RTRIM(t.EmployeeName) + N'（' + RTRIM(t.EmployeeNo) + N'）'
               + CASE WHEN LTRIM(RTRIM(t.Remark)) = N'' THEN N'' ELSE N'  ' + RTRIM(t.Remark) END
               + NCHAR(10)
        FROM dbo.MonthlyEarlyShiftSchedule AS t WITH(NOLOCK)
        WHERE t.IsCancel = 0 AND t.ShiftDate >= @MonthStart AND t.ShiftDate < @MonthEnd
        ORDER BY t.ShiftDate, t.ShiftName;

        IF @SatCount = 0 AND @EarlyCount = 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:当月没有排班数据，不推送';
            RETURN -1;
        END;

        /* ---------- 推送 ---------- */
        DECLARE @PushMsg NVARCHAR(MAX) = N'';
        DECLARE @WXReturn NVARCHAR(200) = N'';
        DECLARE @Result INT = 0;
        /* EXEC 的参数值只能是常量或变量，表达式要先算好 */
        DECLARE @KeyTrim VARCHAR(100) = RTRIM(@WXKey);

        IF @SatCount > 0
        BEGIN
            SET @PushMsg = N'【周六值班排班】' + CONVERT(VARCHAR(7), @MonthStart, 120) + NCHAR(10) + @SatMsg;

            EXEC @Result = dbo.API_SendWXGroupMsg
                @Key = @KeyTrim,
                @Msg = @PushMsg,
                @Workcode = @Mentions,
                @Type = 'text',
                @ReturnMessage = @WXReturn OUTPUT;

            IF @Result <> 0
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:周六值班排班推送失败，' + ISNULL(@WXReturn, N'');
                RETURN -1;
            END;
        END;

        IF @EarlyCount > 0
        BEGIN
            SET @PushMsg = N'【每月早班排班】' + CONVERT(VARCHAR(7), @MonthStart, 120) + NCHAR(10) + @EarlyMsg;

            EXEC @Result = dbo.API_SendWXGroupMsg
                @Key = @KeyTrim,
                @Msg = @PushMsg,
                @Workcode = @Mentions,
                @Type = 'text',
                @ReturnMessage = @WXReturn OUTPUT;

            IF @Result <> 0
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:每月早班排班推送失败，' + ISNULL(@WXReturn, N'');
                RETURN -1;
            END;
        END;

        SET @I_ReturnMessage = N'ServerMessage:推送完成（周六值班 '
               + CAST(@SatCount AS NVARCHAR(10))
               + N' 行，早班 '
               + CAST(@EarlyCount AS NVARCHAR(10))
               + N' 行）';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
        (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES
        (
            N'Txn_DutySchedulePush', N'SQL_EXCEPTION', N'CATCH',
            N'推送排班数据异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + @ErrMsg;
        RETURN -1;
    END CATCH
END;
GO
