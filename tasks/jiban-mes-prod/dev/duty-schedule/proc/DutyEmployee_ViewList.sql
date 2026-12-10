-- 需求：值班/早班排班维护页
-- 过程：DutyEmployee_ViewList —— 排班人员值列表（固定四人）
-- 目标库：基板 MES 正式 jiban-mes-prod
-- 四人：卓镇宇 1003439 / 熊思思 1003153 / 杨欣雨 1003076 / 饶友明 2061399

IF OBJECT_ID(N'dbo.DutyEmployee_ViewList', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.DutyEmployee_ViewList AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[DutyEmployee_ViewList]
    @QueryParameter NVARCHAR(100) = '',
    @I_OrBitUserId  CHAR(12) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SELECT u.EmployeeNo      AS EmployeeNo,
               u.UserDescription AS EmployeeName
        FROM dbo.SysUser AS u WITH(NOLOCK)
        WHERE LTRIM(RTRIM(ISNULL(u.EmployeeNo, N''))) IN (N'1003439', N'1003153', N'1003076', N'2061399')
        ORDER BY u.EmployeeNo;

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
            N'DutyEmployee_ViewList', N'SQL_EXCEPTION', N'CATCH',
            N'排班人员值列表异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        RETURN -1;
    END CATCH
END;
GO
