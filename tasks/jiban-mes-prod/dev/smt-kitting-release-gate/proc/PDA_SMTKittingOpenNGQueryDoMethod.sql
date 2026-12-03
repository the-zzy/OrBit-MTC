-- =============================================
-- Description:	SMT 套料检查 —— 报表 L2「未闭环 NG」
-- Remark:		取数过程，挂在 QUMR 插件「上料记录查询」的「套料/物料核对记录查询」页签。
--				口径：核对流水里结论=NG(1) 且闭环状态=未闭环(1) 的行 —— 即
--				「点了 NG 却没人点 OK」的遗留项（跨班次也不消，验收标准 #14）。
--				人工撤销的记录不算未闭环（撤销后回到未纳管），撤销流水看「核对流水」那张表。
--				只读，不写库。
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingOpenNGQueryDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingOpenNGQueryDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingOpenNGQueryDoMethod]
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
    @MachineNumber NVARCHAR(50) = '' ,            --机台编号，空=全部
    @MOName NVARCHAR(50) = ''                    --工单号，空=全部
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

        SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));

        SELECT  CONVERT(VARCHAR(10), L.ShiftDate, 120)                        AS 班次日期,
                CASE L.ShiftCode
                    WHEN 'D' THEN N'D班(07:30-18:30)'
                    WHEN 'N' THEN N'N班(18:30-次日07:30)'
                    ELSE L.ShiftCode
                END                                                             AS 班次,
                L.MachineNumber                                                 AS 机台编号,
                L.Side                                                          AS 面别,
                ISNULL(M.MOName, L.MOId)                                        AS 工单号,
                L.ConfirmTime                                                   AS NG时间,
                L.ConfirmOperator                                               AS 品质工号,
                L.AbnormalCount                                                 AS 异常数,
                DATEDIFF(MINUTE, L.ConfirmTime, GETDATE())                      AS 已等待分钟,
                CASE ISNULL(R.ReleaseStatus, 0)
                    WHEN 1 THEN N'仍拦截(NG)'
                    WHEN 2 THEN N'已放行(OK)'
                    ELSE N'待点OK'
                END                                                             AS 门禁当前状态,
                CASE WHEN EXISTS
                     ( SELECT 1
                       FROM   dbo.SMTKittingReleaseLog R2 WITH ( NOLOCK )
                       WHERE  R2.MOId = L.MOId
                       AND    R2.MachineNumber = L.MachineNumber
                       AND    R2.Side = L.Side
                       AND    R2.ConfirmSource = 'SYS_RESET'
                       AND    R2.ConfirmTime > L.ConfirmTime )
                     THEN N'是' ELSE N'否' END                                  AS 班次已重置,
                L.Remark                                                        AS 备注
        FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
        LEFT JOIN dbo.MO M WITH ( NOLOCK )
               ON M.MOId = L.MOId
        LEFT JOIN dbo.SMTKittingRelease R WITH ( NOLOCK )
               ON R.MOId = L.MOId
               AND R.MachineNumber = L.MachineNumber
               AND R.Side = L.Side
               AND R.IsCancel = 0
        WHERE   L.ConfirmSource = 'EMP'
        AND     L.ResultStatus = 1
        AND     L.ClosureStatus = 1
        AND     L.ShiftDate >= @FromDate
        AND     L.ShiftDate <= @ToDate
        AND     ( @MachineNumber = '' OR L.MachineNumber = @MachineNumber )
        AND     ( @MOName = '' OR ISNULL(M.MOName, '') = @MOName )
        ORDER BY L.ConfirmTime DESC;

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
            'PDA_SMTKittingOpenNGQueryDoMethod',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'SMT套料检查未闭环NG清单查询异常',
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
