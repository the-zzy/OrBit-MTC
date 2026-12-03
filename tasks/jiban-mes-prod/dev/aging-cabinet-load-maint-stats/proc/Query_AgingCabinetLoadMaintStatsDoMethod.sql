/* ============================================================
 * Query_AgingCabinetLoadMaintStatsDoMethod
 * 老化柜负载维保统计（查询元对象 AgingCabinetLoadMaintStats 的取数过程）
 *
 * 库：基板 MES（OrBitXIZC）
 * 按钮：MaintSummary（汇总查询）/ MaintDetail（明细查询），按 @I_Sender 区分
 *
 * 发布注意：
 *   - 空壳 + ALTER，可重复执行（不 DROP、不覆盖式 CREATE）
 *   - 12 个固定接口参数原样带上
 *   - 业务参数名与元对象 MainViewParameter 'AssetNum,LoadCode,DateFrom,DateTo' 一一对应
 *   - 无显式事务；TRY/CATCH 写 SqlProcedureIssueLog；成功 RETURN 0，失败 RETURN -1
 *   - 结果集 = 网格列（顺序即列序）
 * ============================================================ */

IF OBJECT_ID(N'dbo.Query_AgingCabinetLoadMaintStatsDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Query_AgingCabinetLoadMaintStatsDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS AssetNum; END');
GO

ALTER PROCEDURE [dbo].[Query_AgingCabinetLoadMaintStatsDoMethod]
    @I_Sender NVARCHAR(200) = '',
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKid CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = '',
    @AssetNum NVARCHAR(50) = '',
    @LoadCode NVARCHAR(80) = '',
    @DateFrom DATETIME = NULL,
    @DateTo DATETIME = NULL
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_ExceptionFieldName = N'';
        SET @AssetNum = RTRIM(LTRIM(ISNULL(@AssetNum, N'')));
        SET @LoadCode = RTRIM(LTRIM(ISNULL(@LoadCode, N'')));

        IF @DateTo IS NULL
            SET @DateTo = DATEADD(DAY, 1, CONVERT(DATE, GETDATE()));
        IF @DateFrom IS NULL
            SET @DateFrom = DATEADD(MONTH, -3, @DateTo);

        /* ---------- 汇总查询 ---------- */
        IF @I_Sender = N'MaintSummary' OR ISNULL(@I_Sender, N'') = N''
        BEGIN
            SELECT
                d.AssetNum,
                d.Descriptionx,
                SUM(CASE WHEN log.OpType = N'维修' THEN 1 ELSE 0 END) AS RepairCount,
                SUM(CASE WHEN log.OpType = N'报废' THEN 1 ELSE 0 END) AS MaintScrapCount,
                SUM(CASE WHEN log.OpType = N'更换' THEN 1 ELSE 0 END) AS MaintReplaceCount
            FROM dbo.AgingCabinetLoadMaintLog log WITH (NOLOCK)
            INNER JOIN dbo.AssetDetail d WITH (NOLOCK) ON d.AssetDetailId = log.AssetDetailId
            WHERE d.TypeName = N'老化柜'
              AND log.CreateDate >= @DateFrom AND log.CreateDate < @DateTo
              AND (d.AssetNum = @AssetNum OR @AssetNum = N'')
              AND (log.LoadCode = @LoadCode OR @LoadCode = N'')
            GROUP BY d.AssetNum, d.Descriptionx
            ORDER BY d.AssetNum;

            SET @I_ReturnMessage = N'ServerMessage:查询成功';
            RETURN 0;
        END

        /* ---------- 明细查询 ---------- */
        IF @I_Sender = N'MaintDetail'
        BEGIN
            SELECT
                d.AssetNum,
                d.Descriptionx,
                log.LoadCode,
                l.LoadSeq,
                log.OpType AS MaintOpType,
                log.ScrapReason,
                log.Operator,
                p.PersonName,
                CONVERT(VARCHAR(20), log.CreateDate, 120) AS MaintOpTime
            FROM dbo.AgingCabinetLoadMaintLog log WITH (NOLOCK)
            INNER JOIN dbo.AssetDetail d WITH (NOLOCK) ON d.AssetDetailId = log.AssetDetailId
            LEFT JOIN dbo.AgingCabinetLoad l WITH (NOLOCK)
                ON l.LoadCode = log.LoadCode AND l.AssetDetailId = log.AssetDetailId AND l.IsCancel = 0
            LEFT JOIN dbo.PersonInfo p WITH (NOLOCK) ON p.PersonNumber = log.Operator
            WHERE d.TypeName = N'老化柜'
              AND log.CreateDate >= @DateFrom AND log.CreateDate < @DateTo
              AND (d.AssetNum = @AssetNum OR @AssetNum = N'')
              AND (log.LoadCode = @LoadCode OR @LoadCode = N'')
            ORDER BY d.AssetNum, l.LoadSeq, log.CreateDate DESC;

            SET @I_ReturnMessage = N'ServerMessage:查询成功';
            RETURN 0;
        END

        SET @I_ReturnMessage = N'ServerMessage:未知查询按钮';
        RETURN -1;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            N'Query_AgingCabinetLoadMaintStatsDoMethod', N'SQL_EXCEPTION', N'CATCH', N'维保统计查询异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + @ErrMsg;
        RETURN -1;
    END CATCH
END;
GO
