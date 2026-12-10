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

        SET @MonthStart = TRY_CONVERT(DATE, LTRIM(RTRIM(@DutyMonth)) + '-01', 120);
        IF @MonthStart IS NOT NULL
            SET @MonthEnd = DATEADD(MONTH, 1, @MonthStart);

        IF @MonthStart IS NULL OR @MonthEnd IS NULL
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(10))   AS ShiftDate,
                   CAST(N'' AS NVARCHAR(20))   AS ShiftName,
                   CAST(N'' AS NVARCHAR(50))   AS EmployeeNo,
                   CAST(N'' AS NVARCHAR(50))   AS EmployeeName,
                   CAST(N'' AS NVARCHAR(200))  AS Remark;
            SET @I_ReturnMessage = N'ServerMessage:未指定月份';
            RETURN 0;
        END;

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

        SET @I_ReturnMessage = N'ServerMessage:读取成功';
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
