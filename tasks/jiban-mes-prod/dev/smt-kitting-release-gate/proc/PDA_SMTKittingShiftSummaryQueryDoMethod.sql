-- =============================================
-- Description:	SMT 套料检查 —— 报表 L3「按班汇总」
-- Remark:		取数过程，挂在 QUMR 插件「上料记录查询」的「套料/物料核对记录查询」页签。
--				口径：按班次（ShiftDate + ShiftCode）聚合核对流水。
--				人工撤销（ConfirmSource='EMP_CANCEL'）单独计数，不算扫描台次、不算 NG 次数。
--				只读，不写库。
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingShiftSummaryQueryDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingShiftSummaryQueryDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingShiftSummaryQueryDoMethod]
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
    @BeginDate DATETIME = '' ,                    --班次日期 起（留空=近 7 天）
    @EndDate DATETIME = '' ,                      --班次日期 止（留空=今天）
    @ShiftCode VARCHAR(4) = '' ,                  --班次，空=全部（D/N）
    @MOName NVARCHAR(50) = ''                     --工单号，空=全部
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        -- 开始日期必填：不填就等于查全量，数据量会爆
        IF ISNULL(@BeginDate, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请先选择开始日期!';
            RETURN -1;
        END;

        DECLARE @FromDate DATE = CAST(@BeginDate AS DATE);
        DECLARE @ToDate DATE = CASE WHEN ISNULL(@EndDate, '') = ''
                                    THEN CAST(GETDATE() AS DATE)
                                    ELSE CAST(@EndDate AS DATE) END;

        IF @FromDate > @ToDate
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:开始日期不能晚于结束日期!';
            RETURN -1;
        END;

        -- 防爆：跨度不超过 1 年
        IF DATEDIFF(DAY, @FromDate, @ToDate) > 366
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:查询跨度不能超过一年，请缩小开始日期范围!';
            RETURN -1;
        END;

        SELECT  CONVERT(VARCHAR(10), L.ShiftDate, 120)                        AS 班次日期,
                CASE L.ShiftCode
                    WHEN 'D' THEN N'D班(07:30-18:30)'
                    WHEN 'N' THEN N'N班(18:30-次日07:30)'
                    ELSE L.ShiftCode
                END                                                             AS 班次,
                COUNT(DISTINCT CASE WHEN L.ConfirmSource = 'EMP' THEN L.MachineNumber END) AS 扫描机台数,
                SUM(CASE WHEN L.ConfirmSource = 'EMP' THEN 1 ELSE 0 END)      AS 扫描台次,
                SUM(CASE WHEN L.ResultStatus = 1 THEN 1 ELSE 0 END)            AS NG次数,
                COUNT(DISTINCT CASE WHEN L.ResultStatus = 1 THEN L.MachineNumber END) AS NG机台数,
                SUM(CASE WHEN L.ResultStatus = 1 AND L.ClosureStatus = 1 THEN 1 ELSE 0 END) AS 未闭环数,
                SUM(CASE WHEN L.ResultStatus = 1 THEN L.AbnormalCount ELSE 0 END) AS 异常总数,
                ISNULL(SUM(CASE WHEN L.ConfirmSource = 'EMP_CANCEL' THEN 1 ELSE 0 END), 0) AS 撤销次数,
                COUNT(DISTINCT CASE WHEN L.ConfirmSource = 'EMP_CANCEL' THEN L.MachineNumber END) AS 撤销机台数,
                CASE WHEN SUM(CASE WHEN L.ResultStatus = 1 THEN 1 ELSE 0 END) = 0 THEN CAST(100.0 AS DECIMAL(5,2))
                     ELSE CAST(SUM(CASE WHEN L.ResultStatus = 1 AND L.ClosureStatus = 2 THEN 1 ELSE 0 END) * 100.0
                                / SUM(CASE WHEN L.ResultStatus = 1 THEN 1 ELSE 0 END) AS DECIMAL(5,2))
                END                                                             AS 闭环率,
                CAST(ISNULL(AVG(CASE WHEN L.ResultStatus = 1 AND L.ClosureStatus = 1
                                     THEN DATEDIFF(MINUTE, L.ConfirmTime, GETDATE()) END), 0) AS DECIMAL(10,1))
                                                                               AS 平均等待分钟
        FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
        LEFT JOIN dbo.MO M WITH ( NOLOCK )
               ON M.MOId = L.MOId
        WHERE   L.ConfirmSource NOT IN ('SYS_PUSH', 'SYS_SHADOW')
        AND     L.ShiftDate >= @FromDate
        AND     L.ShiftDate <= @ToDate
        AND     ( @ShiftCode = '' OR L.ShiftCode = @ShiftCode )
        AND     ( @MOName = '' OR ISNULL(M.MOName, '') = @MOName )
        GROUP BY L.ShiftDate, L.ShiftCode
        ORDER BY L.ShiftDate DESC, L.ShiftCode DESC;

        SET @I_ReturnMessage = N'ServerMessage:获取数据成功!';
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
            'PDA_SMTKittingShiftSummaryQueryDoMethod',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'SMT套料检查按班汇总报表查询异常',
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
