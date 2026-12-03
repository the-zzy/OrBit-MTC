-- =============================================
-- Description:	SMT 套料检查 —— 报表 L1「核对流水」
-- Remark:		取数过程，挂在 QUMR 插件「上料记录查询」的「套料/物料核对记录查询」页签。
--				口径按**班次日期**（ShiftDate）过滤：D 班 07:30~18:30，N 班 18:30~次日 07:30。
--				人工撤销记录（ConfirmSource='EMP_CANCEL'）也在结果里，显示「品质撤销 / 已撤销」。
--				只读，不写库。
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingLogQueryDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingLogQueryDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingLogQueryDoMethod]
    @I_Sender NVARCHAR(200) = '' ,                --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,                --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,            --插件命令
    @I_OrBitUserId CHAR(12) = '' ,               --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,         --用户名
    @I_ResourceId CHAR(12) = '' ,                --资源ID
    @I_ResourceName NVARCHAR(100) = '' ,          --资源名
    @I_PKid CHAR(12) = '' ,                       --主键
    @I_ParentPKId CHAR(12) = '' ,                 --父级主键
    @I_Parameter NVARCHAR(100) = '' ,             --插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @BeginDate DATETIME = '' ,                    --班次日期 起（留空=近 7 天）
    @EndDate DATETIME = '' ,                      --班次日期 止（留空=今天）
    @ShiftCode VARCHAR(4) = '' ,                  --班次，空=全部（D/N）
    @MachineNumber NVARCHAR(50) = '' ,            --机台编号，空=全部
    @MOName NVARCHAR(50) = '' ,                   --工单号，空=全部
    @ResultStatus VARCHAR(10) = ''                --核对结论，空=全部（1=NG 2=OK 3=待点OK 0=班次重置）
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
                CASE L.ConfirmSource
                    WHEN 'EMP' THEN N'品质核对'
                    WHEN 'EMP_CANCEL' THEN N'品质撤销'
                    WHEN 'SYS_RESET' THEN N'班次重置'
                    ELSE L.ConfirmSource
                END                                                             AS 核对来源,
                CASE WHEN L.ConfirmOperator = 'SYSTEM' THEN N'系统自动刷新'
                     ELSE L.ConfirmOperator END                                 AS 确认人,
                L.ConfirmTime                                                   AS 确认时间,
                CASE L.ResultStatus
                    WHEN 1 THEN N'NG-不通过'
                    WHEN 2 THEN N'OK-已放行'
                    WHEN 3 THEN N'待点OK'
                    WHEN 0 THEN N'班次重置放行'
                    WHEN 4 THEN N'已撤销'
                    ELSE N'其他'
                END                                                             AS 核对结论,
                L.AbnormalCount                                                 AS 异常数,
                L.SlotTotal                                                     AS 站位总数,
                L.SlotOK                                                        AS 正常站位,
                L.SlotMiss                                                      AS 未扫描,
                L.SlotMismatch                                                  AS 料号不符,
                L.SlotReplace                                                   AS 替代料,
                L.SlotDataIssue                                                 AS 数据问题,
                CASE L.ClosureStatus
                    WHEN 1 THEN N'未闭环'
                    WHEN 2 THEN N'已闭环'
                    ELSE N'不适用'
                END                                                             AS 闭环状态,
                L.RoundNo                                                       AS 核对轮次,
                L.DurationSec                                                   AS 耗时秒,
                L.Remark                                                        AS 备注
        FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
        LEFT JOIN dbo.MO M WITH ( NOLOCK )
               ON M.MOId = L.MOId
        WHERE   L.ConfirmSource NOT IN ('SYS_PUSH', 'SYS_SHADOW')
        AND     L.ShiftDate >= @FromDate
        AND     L.ShiftDate <= @ToDate
        AND     ( @ShiftCode = '' OR L.ShiftCode = @ShiftCode )
        AND     ( @MachineNumber = '' OR L.MachineNumber = @MachineNumber )
        AND     ( @MOName = '' OR ISNULL(M.MOName, '') = @MOName )
        AND     ( @ResultStatus = '' OR L.ResultStatus = TRY_CONVERT(INT, @ResultStatus) )
        ORDER BY L.ShiftDate DESC, L.ConfirmTime DESC;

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
            'PDA_SMTKittingLogQueryDoMethod',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'SMT套料检查核对流水报表查询异常',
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
