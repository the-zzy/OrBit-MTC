-- =============================================
-- Description:	SMT 套料放行门禁判定（只读）
-- Remark:		供 PDA_SMTCheckMLotInput / PDA_SMTCheckMLotInput2 在写上料记录前调用。
--              只读、不写库、不取号、不开事务；判定自身出错时放行（fail-open）。
--              返回：@IsBlocked = 1 表示应拦截，@BlockMessage 给出拦截原因。
-- 环境：基板 MES
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingGateCheck', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingGateCheck AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingGateCheck]
    @MOId          CHAR(12) = '',
    @MOName        NVARCHAR(50) = '',
    @MachineNumber NVARCHAR(50) = '',
    @Side          NVARCHAR(10) = '',
    @SMTMountId    CHAR(12) = '',
    @SLotNO        NVARCHAR(50) = '',
    @IsBlocked     BIT = 0 OUTPUT,
    @BlockMessage  NVARCHAR(500) = '' OUTPUT
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY

        SET @IsBlocked = 0;
        SET @BlockMessage = '';

        SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));
        SET @Side = UPPER(LTRIM(RTRIM(@Side)));
        SET @SLotNO = UPPER(LTRIM(RTRIM(@SLotNO)));
        -- 机台号写法归一化（现场有 "S08 01" 空格写法，库里是 "S08_01" 下划线）
        SET @MachineNumber = REPLACE(REPLACE(@MachineNumber, ' ', '_'), '-', '_');

        -- 门禁总开关：关闭即完全回到现状
        IF ISNULL(( SELECT TOP 1 P.ParameterValue
                    FROM    dbo.SysParameter P WITH ( NOLOCK )
                    WHERE   P.ParameterName = 'SMTKittingGateEnabled' ), '0') <> '1'
        BEGIN
            RETURN 0;
        END;

        DECLARE @Now DATETIME = GETDATE();
        DECLARE @T0730 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '07:30:00');
        DECLARE @T1830 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '18:30:00');
        DECLARE @ResetTime DATETIME;
        DECLARE @ShiftDate DATE;
        DECLARE @ShiftCode VARCHAR(4);

        IF @Now >= @T1830
        BEGIN
            SET @ResetTime = @T1830;
            SET @ShiftDate = CAST(@Now AS DATE);
            SET @ShiftCode = 'N';
        END
        ELSE IF @Now >= @T0730
        BEGIN
            SET @ResetTime = @T0730;
            SET @ShiftDate = CAST(@Now AS DATE);
            SET @ShiftCode = 'D';
        END
        ELSE
        BEGIN
            SET @ResetTime = DATEADD(DAY, -1, @T1830);
            SET @ShiftDate = CAST(DATEADD(DAY, -1, @Now) AS DATE);
            SET @ShiftCode = 'N';
        END;

        -- 影子模式：判定照做，**只记录不拦**。
        -- 参数 SMTKittingGateShadowMode=1 时，命中拦截的也放行，只往流水表写一条 SYS_SHADOW 记录，
        -- 用来观察"如果真拦会拦多少次、拦在哪些站位"，跑 1~2 周再决定要不要开真拦。
        DECLARE @ShadowMode VARCHAR(10) = ISNULL(( SELECT TOP 1 P.ParameterValue
                                                   FROM    dbo.SysParameter P WITH ( NOLOCK )
                                                   WHERE   P.ParameterName = 'SMTKittingGateShadowMode' ), '0');

        -- 工单兜底：界面只给工单号时，自己查工单ID
        -- ⚠️ 填了工单号就以工单号为准重查（客户端可能带着上一次的 MOId 残留）
        IF ISNULL(@MOName, '') <> ''
        BEGIN
            SET @MOId = '';
            SELECT TOP 1 @MOId = MO.MOId
            FROM    dbo.MO WITH ( NOLOCK )
            WHERE   MO.MOName = @MOName OR MO.MOName = '00' + @MOName;
        END;

        -- 没到站位动作（扫机台 / 扫批号）→ 放行
        IF ISNULL(@SLotNO, '') = ''
            RETURN 0;

        -- 没有工单 → 视为未纳管，放行
        IF ISNULL(@MOId, '') = ''
            RETURN 0;

        DECLARE @ReleaseId CHAR(12) = '';
        DECLARE @ReleaseStatus INT = 0;
        DECLARE @AbnormalCount INT = 0;
        DECLARE @ModifyDate DATETIME;
        DECLARE @StateSMTMountId CHAR(12) = '';

        SELECT TOP 1
                @ReleaseId = R.SMTKittingReleaseId,
                @ReleaseStatus = R.ReleaseStatus,
                @AbnormalCount = R.AbnormalCount,
                @ModifyDate = R.ModifyDate,
                @StateSMTMountId = R.SMTMountId
        FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
        WHERE   R.MOId = @MOId
        AND     R.MachineNumber = @MachineNumber
        AND     R.Side = @Side
        AND     R.IsCancel = 0
        ORDER BY R.ModifyDate DESC;

        -- 未纳管：无状态行 / 贴片表已换 → 放行
        IF ISNULL(@ReleaseId, '') = ''
            RETURN 0;

        -- 2026-12-03 客户口径：**不做定时撤销管控**。
        -- 原来这里按 07:30 / 18:30 班次重置点自动放行（等于每天两次把管控清掉），
        -- 现在核对状态一直有效，直到品质点 OK（ReleaseStatus=2）或人工撤销（SMTKittingCancel）。
        -- IF ISNULL(@ModifyDate, '1900-01-01') < @ResetTime
        --     RETURN 0;

        IF ISNULL(@StateSMTMountId, '') <> '' AND ISNULL(@SMTMountId, '') <> ''
        AND @StateSMTMountId <> @SMTMountId
            RETURN 0;

        -- 已放行 → 放行
        IF @ReleaseStatus = 2
            RETURN 0;

        -- NG 或待确认：异常站位（修复通道）放行，其余拦截
        IF EXISTS ( SELECT  1
                    FROM    dbo.SMTKittingReleaseItem I WITH ( NOLOCK )
                    WHERE   I.SMTKittingReleaseId = @ReleaseId
                    AND     I.SLotNO = @SLotNO
                    AND     I.IsCancel = 0
                    AND     I.AbnormalType IN ( 1, 2 ) )
        BEGIN
            RETURN 0;
        END;

        SET @IsBlocked = 1;

        IF @ReleaseStatus = 0
            SET @BlockMessage = N'该机台套料已核对无异常，等待品质点 OK 放行。当前站位 [' + @SLotNO + N'] 暂不允许上料。';
        ELSE
            SET @BlockMessage = N'该机台套料未通过（异常 ' + CAST(@AbnormalCount AS NVARCHAR(10))
                             + N' 处），仅允许处理异常站位。当前站位 [' + @SLotNO + N'] 不在异常清单内，请先完成套料核对。';

        -- 影子模式：只记录不拦（现场无感，事后统计"如果真拦会拦多少次"）
        IF @ShadowMode = '1'
        BEGIN
            INSERT INTO dbo.SMTKittingReleaseLog
            (
                MOId, MachineNumber, Side, SMTMountId, ShiftDate, ShiftCode, RoundNo,
                ConfirmSource, ConfirmOperator, ConfirmTime, ResultStatus, StatusBeforeReset, ClosureStatus,
                SlotTotal, SlotOK, SlotMiss, SlotMismatch, SlotReplace, SlotDataIssue, AbnormalCount,
                DurationSec, Remark, CreateDate
            )
            VALUES  (
                @MOId, @MachineNumber, @Side, @StateSMTMountId, @ShiftDate, @ShiftCode, 0,
                'SYS_SHADOW', 'SYSTEM', GETDATE(), 1, @ReleaseStatus, 0,
                0, 0, 0, 0, 0, 0, @AbnormalCount,
                0, N'影子模式：本次应拦截但已放行。' + @BlockMessage, GETDATE()
            );

            SET @IsBlocked = 0;
            SET @BlockMessage = '';
            RETURN 0;
        END;

        RETURN 0;
    END TRY
    BEGIN CATCH
        -- 门禁自身出错 → 放行，不锁产线
        SET @IsBlocked = 0;
        SET @BlockMessage = '';
        RETURN 0;
    END CATCH
END;
GO
