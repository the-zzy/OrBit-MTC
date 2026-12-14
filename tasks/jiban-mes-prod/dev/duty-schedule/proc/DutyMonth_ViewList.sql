-- 需求：值班/早班排班维护页
-- 过程：DutyMonth_ViewList —— 月份值列表（动态：上个月 / 这个月 / 下个月，按 GETDATE() 算）
-- 目标库：基板 MES 正式 jiban-mes-prod
-- 用途：页面参数 DutyMonth 的下拉（IsValueListUsage=1）
-- 值格式 yyyy-MM，四个服务端过程都按这个格式解析；解析不出按当月兜底

IF OBJECT_ID(N'dbo.DutyMonth_ViewList', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.DutyMonth_ViewList AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[DutyMonth_ViewList]
    @QueryParameter NVARCHAR(100) = '',
    @I_OrBitUserId  CHAR(12) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @ThisMonth DATE = DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1);

        SELECT CONVERT(VARCHAR(7), DATEADD(MONTH, -1, @ThisMonth), 120) AS DutyMonth
        UNION ALL
        SELECT CONVERT(VARCHAR(7), @ThisMonth, 120)
        UNION ALL
        SELECT CONVERT(VARCHAR(7), DATEADD(MONTH, 1, @ThisMonth), 120);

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
            N'DutyMonth_ViewList', N'SQL_EXCEPTION', N'CATCH',
            N'月份值列表异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        RETURN -1;
    END CATCH
END;
GO
