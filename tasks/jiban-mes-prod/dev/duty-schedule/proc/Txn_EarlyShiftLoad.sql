-- 需求：值班/早班排班维护页
-- 过程：Txn_EarlyShiftLoad —— 读「每月早班排班」网格数据
-- 目标库：基板 MES 正式 jiban-mes-prod
-- 业务参数：@DutyMonth  月份，格式 yyyy-MM（空则回空行清网格）

IF OBJECT_ID(N'dbo.Txn_EarlyShiftLoad', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Txn_EarlyShiftLoad AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[Txn_EarlyShiftLoad]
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

        /* 当月有数据就回数据；没有也回一行带类型的空行 ——
           客户端在 0 行结果集下不建列，网格会整块空白（2026-12-11 现场反馈）。 */
        IF EXISTS (
            SELECT 1 FROM dbo.MonthlyEarlyShiftSchedule AS x WITH(NOLOCK)
            WHERE x.IsCancel = 0
              AND x.ShiftDate >= @MonthStart
              AND x.ShiftDate <  @MonthEnd
        )
        BEGIN
            SELECT CONVERT(VARCHAR(10), t.ShiftDate, 23) AS ShiftDate,
                   RTRIM(t.ShiftName)                   AS ShiftName,
                   RTRIM(t.EmployeeNo)                  AS EmployeeNo,
                   RTRIM(t.EmployeeName)                AS EmployeeName,
                   RTRIM(t.Remark)                      AS Remark
            FROM dbo.MonthlyEarlyShiftSchedule AS t WITH(NOLOCK)
            WHERE t.IsCancel = 0
              AND t.ShiftDate >= @MonthStart
              AND t.ShiftDate <  @MonthEnd
            ORDER BY t.ShiftDate, t.ShiftName;
        END
        ELSE
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(10))  AS ShiftDate,
                   CAST(N'' AS NVARCHAR(20))  AS ShiftName,
                   CAST(N'' AS NVARCHAR(50))  AS EmployeeNo,
                   CAST(N'' AS NVARCHAR(50))  AS EmployeeName,
                   CAST(N'' AS NVARCHAR(200)) AS Remark;
        END;

        /* 读取是页面打开时的常规动作，不回提示消息（客户端会把 ServerMessage 弹成提示框） */
        SET @I_ReturnMessage = N'';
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
            N'Txn_EarlyShiftLoad', N'SQL_EXCEPTION', N'CATCH',
            N'读取每月早班排班异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + @ErrMsg;
        RETURN -1;
    END CATCH
END;
GO
