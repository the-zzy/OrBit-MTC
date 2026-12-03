-- =============================================
-- Description:	SMT套料核对 —— 撤销本次核对结论
-- Remark:		独立移动事务「SMTKittingCancel」调用。
--              作废当前「工单 + 机台 + 面别」这条未作废的核对状态（SMTKittingRelease.IsCancel=1）
--              及其异常明细（SMTKittingReleaseItem.IsCancel=1），
--              并写一条撤销流水（ConfirmSource='EMP_CANCEL'，ResultStatus=4）。
--              撤销后门禁查不到有效状态行 → 按「未纳管」放行，品质可以重新扫一次核对。
--              历史行不删，只是标记作废，流水可追溯。
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingCancel', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingCancel AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingCancel]
    @I_Sender NVARCHAR(200) = '' ,                --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @MOName NVARCHAR(50) = '' ,                   --工单号
    @Side NVARCHAR(50) = '' ,                     --面别
    @MachineNumber NVARCHAR(50) = '' ,            --机器编号
    @Operator NVARCHAR(100) = '' ,                --操作员
    @CancelReason NVARCHAR(200) = ''              --撤销原因
AS
BEGIN

    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        ------------------------------------------------------------
        -- 0. 归一化 + 入参校验
        --    机台号写法现场两种混用（"S08 01" / "S08_01"），不统一就一条都对不上
        ------------------------------------------------------------
        SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));
        SET @MachineNumber = REPLACE(REPLACE(@MachineNumber, ' ', '_'), '-', '_');
        SET @Side = UPPER(LTRIM(RTRIM(@Side)));
        SET @MOName = LTRIM(RTRIM(@MOName));
        SET @CancelReason = LTRIM(RTRIM(@CancelReason));

        IF ISNULL(@MOName, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请先输入工单号!';
            RETURN -1;
        END;

        IF ISNULL(@Side, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请选择面别!';
            RETURN -1;
        END;

        IF ISNULL(@MachineNumber, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请扫描机器编号!';
            RETURN -1;
        END;

        IF ISNULL(@Operator, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请填写操作员!';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 1. 工单号 → 工单ID
        --    界面常传去掉前导 00 的 10 位工单号，两种写法都认
        ------------------------------------------------------------
        DECLARE @MOId CHAR(12) = '';

        SELECT TOP 1 @MOId = MO.MOId
        FROM    dbo.MO WITH ( NOLOCK )
        WHERE   MO.MOName = @MOName
        OR      MO.MOName = '00' + @MOName;

        IF ISNULL(@MOId, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:工单 [' + @MOName + N'] 无效，请检查!';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 2. 班次（D 班 07:30~18:30，N 班 18:30~次日 07:30）
        ------------------------------------------------------------
        DECLARE @Now DATETIME = GETDATE();
        DECLARE @T0730 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '07:30:00');
        DECLARE @T1830 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '18:30:00');
        DECLARE @ShiftDate DATE;
        DECLARE @ShiftCode VARCHAR(4);

        IF @Now >= @T1830
        BEGIN
            SET @ShiftDate = CAST(@Now AS DATE);
            SET @ShiftCode = 'N';
        END
        ELSE IF @Now >= @T0730
        BEGIN
            SET @ShiftDate = CAST(@Now AS DATE);
            SET @ShiftCode = 'D';
        END
        ELSE
        BEGIN
            SET @ShiftDate = CAST(DATEADD(DAY, -1, @Now) AS DATE);
            SET @ShiftCode = 'N';
        END;

        ------------------------------------------------------------
        -- 3. 找要撤销的核对状态行（同一工单+机台+面别，取最近一条未作废的）
        --    ⚠️ 查之前先置空：SELECT TOP 1 查不到行时变量不会被置空（见 stored-procedure-rules 8.1）
        ------------------------------------------------------------
        DECLARE @ReleaseId CHAR(12) = '';
        DECLARE @ReleaseStatus INT = 0;
        DECLARE @AbnormalCount INT = 0;
        DECLARE @SMTMountId CHAR(12) = '';
        DECLARE @ScanOperator NVARCHAR(50) = '';

        SELECT TOP 1
                @ReleaseId    = R.SMTKittingReleaseId,
                @ReleaseStatus = R.ReleaseStatus,
                @AbnormalCount = R.AbnormalCount,
                @SMTMountId    = R.SMTMountId,
                @ScanOperator  = R.ScanOperator
        FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
        WHERE   R.MOId = @MOId
        AND     R.MachineNumber = @MachineNumber
        AND     R.Side = @Side
        AND     R.IsCancel = 0
        ORDER BY R.ModifyDate DESC;

        IF ISNULL(@ReleaseId, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:工单 ' + @MOName + N' / 机台 ' + @MachineNumber
                                + N' / ' + @Side + N' 面没有可撤销的核对记录。';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 4. 作废状态行 + 异常明细（历史行留着，只标记作废）
        ------------------------------------------------------------
        UPDATE  dbo.SMTKittingRelease
        SET     IsCancel = 1,
                ModifyDate = GETDATE()
        WHERE   SMTKittingReleaseId = @ReleaseId;

        UPDATE  dbo.SMTKittingReleaseItem
        SET     IsCancel = 1,
                ModifyDate = GETDATE()
        WHERE   SMTKittingReleaseId = @ReleaseId
        AND     IsCancel = 0;

        ------------------------------------------------------------
        -- 5. 写撤销流水
        --    ConfirmSource='EMP_CANCEL'（品质人工撤销）
        --    ResultStatus=4（已撤销；1=NG 2=OK 3=待点OK 0=班次重置）
        ------------------------------------------------------------
        DECLARE @RoundNo INT = 1;

        SELECT @RoundNo = COUNT(*) + 1
        FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
        WHERE   L.MOId = @MOId
        AND     L.MachineNumber = @MachineNumber
        AND     L.Side = @Side
        -- 2026-12-03：不做定时撤销管控 → 状态行可能跨班存在，轮次编号不再按班次分段
        AND     L.ConfirmSource = 'EMP_CANCEL';

        INSERT INTO dbo.SMTKittingReleaseLog
        (
            MOId, MachineNumber, Side, SMTMountId, ShiftDate, ShiftCode, RoundNo,
            ConfirmSource, ConfirmOperator, ConfirmTime, ResultStatus, StatusBeforeReset, ClosureStatus,
            SlotTotal, SlotOK, SlotMiss, SlotMismatch, SlotReplace, SlotDataIssue, AbnormalCount,
            DurationSec, Remark, CreateDate
        )
        VALUES  (
            @MOId, @MachineNumber, @Side, @SMTMountId, @ShiftDate, @ShiftCode, @RoundNo,
            'EMP_CANCEL', @Operator, GETDATE(), 4, 0, 0,
            0, 0, 0, 0, 0, 0, @AbnormalCount,
            0,
            CASE WHEN ISNULL(@CancelReason, '') = ''
                 THEN N'撤销本次核对（原结论 ' + CASE @ReleaseStatus WHEN 1 THEN N'NG' WHEN 2 THEN N'OK' ELSE N'待点OK' END + N'）'
                 ELSE N'撤销本次核对：' + @CancelReason + N'（原结论 ' + CASE @ReleaseStatus WHEN 1 THEN N'NG' WHEN 2 THEN N'OK' ELSE N'待点OK' END + N'）'
            END,
            GETDATE()
        );

        ------------------------------------------------------------
        -- 6. 同班次未闭环的 NG 置为已闭环
        --    撤销后这条 NG 不再拦机台，报表里不能还挂着「未闭环」
        ------------------------------------------------------------
        UPDATE  dbo.SMTKittingReleaseLog
        SET     ClosureStatus = 2
        WHERE   MOId = @MOId
        AND     MachineNumber = @MachineNumber
        AND     Side = @Side
        -- 2026-12-03：不做定时撤销管控 → 未闭环 NG 可能挂在上一班，统一闭环（不限班次）
        AND     ClosureStatus = 1;

        ------------------------------------------------------------
        -- 7. 结果集：页面字段
        ------------------------------------------------------------
        SELECT  @MOName            AS MOName,
                @Side              AS Side,
                @MachineNumber     AS MachineNumber,
                @Operator          AS Operator,
                @CancelReason      AS CancelReason,
                CASE WHEN @AbnormalCount > 0
                     THEN N'已撤销（原结论不通过，异常 ' + CAST(@AbnormalCount AS NVARCHAR(10)) + N' 处）'
                     ELSE N'已撤销（原结论待点OK）' END AS CancelResult;

        SET @I_ReturnMessage = N'ServerMessage:已撤销本机台套料核对结论，工单 ' + @MOName
                            + N' + 机台 ' + @MachineNumber + N' + ' + @Side + N' 面，可重新核对。';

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
            OrBitUserId
        )
        VALUES (
            'PDA_SMTKittingCancel',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'SMT套料核对撤销异常',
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
