-- 总装正式 OrBitXIZC · QMS_GetLineMatReturnData_remote 修正（墨西哥转发壳）
-- 基线：库内现行正文（modify_date 2026-07-03 15:39:34 / 1,181 字符）
-- 回滚底本：support/_exec-log/20261201-MXG-LineMatReturn-Fix/baseline_QMS_GetLineMatReturnData_remote.sql
-- 执行：SSMS 连 172.16.8.31，库选 OrBitXIZC，整份执行
--
-- 改动点：
--   ① 判远程过程返回码：@rc <> 0 即返回 -1 并回填消息。原先不看返回码，墨西哥那边失败时这里照样 RETURN 0（故障静默）
--   ② TRY/CATCH：跨库调用报错不再整段抛出，落到 dbo.SqlProcedureIssueLog 并返回 -1
--   ③ 消息带 ServerMessage: 前缀；两处日期校验的返回值统一为 -1
--   ④ 不跨库传 OUTPUT：远端 @I_ReturnMessage 取不回来（跨链接服务器取 OUTPUT 不可靠），
--      失败详情改由墨西哥侧 dbo.SqlProcedureIssueLog 查（_B 的 CATCH 会写）
--
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[QMS_GetLineMatReturnData_remote]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,   --返回的信息,支持多语言
	@StartDate DATETIME = NULL,
	@EndDate DATETIME = NULL
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY

        SET @I_ReturnMessage = '';

        IF @StartDate IS NULL OR @EndDate IS NULL
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:查询条件不能为空!';
            RETURN -1;
        END;

        IF @StartDate > @EndDate
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:开始日期不能大于结束日期!';
            RETURN -1;
        END;

        DECLARE @rc INT;

        EXEC @rc = [10.250.9.38].TV.dbo.QMS_GetLineMatReturnData_B
                @StartDate = @StartDate,
                @EndDate = @EndDate;

        IF @rc <> 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:墨西哥取数过程 QMS_GetLineMatReturnData_B 返回码 '
                + CAST(@rc AS NVARCHAR(10))
                + N'，详情见墨西哥库 dbo.SqlProcedureIssueLog。';
            RETURN -1;
        END;

        SET @I_ReturnMessage = N'ServerMessage:操作成功';

        RETURN 0;

    END TRY
    BEGIN CATCH

        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName,
            IssueType,
            StepCode,
            Message,
            ErrNumber,
            ErrLine,
            ErrMessage,
            ParamBrief
        )
        VALUES (
            N'QMS_GetLineMatReturnData_remote',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'墨西哥退料不良统计转发异常',
            @ErrNum,
            @ErrLine,
            @ErrMsg,
            CONCAT(N'@StartDate=', ISNULL(CONVERT(NVARCHAR(30), @StartDate, 121), N'NULL'),
                N'; @EndDate=', ISNULL(CONVERT(NVARCHAR(30), @EndDate, 121), N'NULL'))
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;

    END CATCH

END;
GO
