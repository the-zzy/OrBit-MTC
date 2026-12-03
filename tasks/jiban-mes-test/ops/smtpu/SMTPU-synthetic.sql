
:ON ERROR EXIT
USE tempdb;
SET NOCOUNT ON;
CREATE TABLE #SysParameter (ParameterName varchar(100), ParameterValue varchar(10));
CREATE TABLE #MO (MOName varchar(50), MOId char(12));
CREATE TABLE #SMTKittingRelease (SMTKittingReleaseId char(12), ReleaseStatus int,
 AbnormalCount int, ModifyDate datetime, SMTMountId char(12), MOId char(12),
 MachineNumber varchar(50), Side varchar(10), IsCancel bit);
CREATE TABLE #SMTKittingReleaseItem (SMTKittingReleaseId char(12), SLotNO varchar(50),
 IsCancel bit, AbnormalType int);
CREATE TABLE #SMTKittingReleaseLog (MOId char(12), MachineNumber varchar(50), Side varchar(10),
 SMTMountId char(12), ShiftDate date, ShiftCode varchar(4), RoundNo int,
 ConfirmSource varchar(20), ConfirmOperator varchar(20), ConfirmTime datetime,
 ResultStatus int, StatusBeforeReset int, ClosureStatus int, SlotTotal int, SlotOK int,
 SlotMiss int, SlotMismatch int, SlotReplace int, SlotDataIssue int, AbnormalCount int,
 DurationSec int, Remark nvarchar(500), CreateDate datetime);
CREATE TABLE #DCBotMinScan (MOId char(12), Side varchar(10));
CREATE TABLE #PcbSideCheck (WorkOrderB varchar(30), CheckResult bit, IsCancel bit, CheckTime datetime);
CREATE TABLE #SqlProcedureIssueLog (ProcName varchar(100), IssueType varchar(30),
 StepCode varchar(30), Message nvarchar(500), ErrNumber int, ErrLine int,
 ErrMessage nvarchar(4000), OrBitUserId char(12));
CREATE TABLE #Results (Scenario varchar(44), Expected int, Actual int, ExpectedLog int,
 ActualLog int, ExpectedMessage nvarchar(100), ActualMessage nvarchar(500));
GO

CREATE PROCEDURE #PDA_SMTKittingGateCheck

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

                    FROM    #SysParameter P WITH ( NOLOCK )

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

                                                   FROM    #SysParameter P WITH ( NOLOCK )

                                                   WHERE   P.ParameterName = 'SMTKittingGateShadowMode' ), '0');



        -- 工单兜底：界面只给工单号时，自己查工单ID

        -- ⚠️ 填了工单号就以工单号为准重查（客户端可能带着上一次的 MOId 残留）

        IF ISNULL(@MOName, '') <> ''

        BEGIN

            SET @MOId = '';

            SELECT TOP 1 @MOId = MO.MOId

            FROM    #MO AS MO WITH ( NOLOCK )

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

        FROM    #SMTKittingRelease R WITH ( NOLOCK )

        WHERE   R.MOId = @MOId

        AND     R.MachineNumber = @MachineNumber

        AND     R.Side = @Side

        AND     R.IsCancel = 0

        ORDER BY R.ModifyDate DESC;



        -- 未纳管：无状态行 / 班次已过 / 贴片表已换 → 放行

        IF ISNULL(@ReleaseId, '') = ''

            RETURN 0;



        IF ISNULL(@ModifyDate, '1900-01-01') < @ResetTime

            RETURN 0;



        IF ISNULL(@StateSMTMountId, '') <> '' AND ISNULL(@SMTMountId, '') <> ''

        AND @StateSMTMountId <> @SMTMountId

            RETURN 0;



        -- 已放行 → 放行

        IF @ReleaseStatus = 2

            RETURN 0;



        -- NG 或待确认：异常站位（修复通道）放行，其余拦截

        IF EXISTS ( SELECT  1

                    FROM    #SMTKittingReleaseItem I WITH ( NOLOCK )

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

            INSERT INTO #SMTKittingReleaseLog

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
-- =============================================

-- Author:      AI

-- Create date: 2026-07-10

-- Description: PCB板上料/换料前校验

--              1. 选择A面时，判断工单是否存在B面生产记录

--              2. 存在B面记录 → 检查B面核验记录是否在4小时有效期内

--              3. 无B面记录 / 非A面 → 直接放行

-- =============================================

CREATE PROCEDURE #PcbSideCheck_ValidateBeforeLoading

    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,

    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,

    @I_LanguageId         CHAR(1) = '1',

    @I_OrBitUserId        CHAR(12) = '',

    @I_OrBitUserName      NVARCHAR(100) = '',

--以上为系统固定接口参数

    @WorkOrder            NVARCHAR(30) = '',

    @Moid                 CHAR(12) = '',

    @Side                 NVARCHAR(10) = ''   -- 面别：A / B

AS

BEGIN

    SET NOCOUNT ON;

    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;



    BEGIN TRY

        -- =============================================

        -- Step 1: 非A面直接放行

        -- =============================================

        IF @Side != N'A'

        BEGIN

            SET @I_ReturnMessage = 'ServerMessage:验证通过';

            RETURN 0;

        END



        -- =============================================

        -- Step 2: 参数校验

        -- =============================================

        IF ISNULL(@WorkOrder, '') = ''

        BEGIN

            SET @I_ReturnMessage = 'ServerMessage:工单号不能为空';

            SET @I_ExceptionFieldName = 'WorkOrder';

            RETURN -1;

        END



        IF ISNULL(@Moid, '') = ''

        BEGIN

            SET @I_ReturnMessage = 'ServerMessage:工单ID不能为空';

            SET @I_ExceptionFieldName = 'Moid';

            RETURN -1;

        END



        -- =============================================

        -- Step 3: 判断工单是否有B面生产记录

        -- =============================================

        IF NOT EXISTS (

            SELECT 1

            FROM #DCBotMinScan WITH(NOLOCK)

            WHERE MOId = @Moid

              AND Side = N'B'

        )

        BEGIN

            -- 无B面记录，无需核验，直接放行

            SET @I_ReturnMessage = 'ServerMessage:验证通过';

            RETURN 0;

        END



        -- =============================================

        -- Step 4: 存在B面记录 → 检查核验记录

        -- =============================================

        DECLARE @LastCheckTime DATETIME



        SELECT TOP 1

            @LastCheckTime = CheckTime

        FROM #PcbSideCheck WITH(NOLOCK)

        WHERE WorkOrderB = @WorkOrder

          AND CheckResult = 1

          AND ISNULL(IsCancel, 0) = 0

        ORDER BY CheckTime DESC;



        IF @LastCheckTime IS NULL

        BEGIN

            SET @I_ReturnMessage = 'ServerMessage:该工单B面已生产，但未进行核验，请先完成B面核验后再生产A面';

            SET @I_ExceptionFieldName = '';

            RETURN -1;

        END



        -- =============================================

        -- Step 5: 检查是否在4小时有效期内

        -- =============================================

        IF @LastCheckTime < DATEADD(HOUR, -4, GETDATE())

        BEGIN

            SET @I_ReturnMessage = 'ServerMessage:核验已过期（超过4小时），请重新进行B面核验。上次核验时间：'

                + CONVERT(NVARCHAR(19), @LastCheckTime, 120);

            SET @I_ExceptionFieldName = '';

            RETURN -1;

        END



        -- =============================================

        -- Step 6: 核验有效，放行

        -- =============================================

        SET @I_ReturnMessage = 'ServerMessage:验证通过';

        RETURN 0;

    END TRY

    BEGIN CATCH

        DECLARE @ErrNum INT = ERROR_NUMBER();

        DECLARE @ErrLine INT = ERROR_LINE();

        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();



        INSERT INTO #SqlProcedureIssueLog (

            ProcName, IssueType, StepCode, Message,

            ErrNumber, ErrLine, ErrMessage, OrBitUserId

        )

        VALUES (

            'PcbSideCheck_ValidateBeforeLoading',

            N'SQL_EXCEPTION', N'CATCH',

            N'PCB板上料校验异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId

        );



        SET @I_ReturnMessage = 'ServerMessage:' + ERROR_MESSAGE();

        SET @I_ExceptionFieldName = '';

        RETURN -1;

    END CATCH

END


GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);
UPDATE #SysParameter SET ParameterValue='0' WHERE ParameterName='SMTKittingGateEnabled';
DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-01 disabled',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);

DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-02 blank slot',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);

DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='99', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-03 missing order',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);
DELETE FROM #SMTKittingRelease;
DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-04 no release row',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);
UPDATE #SMTKittingRelease SET ModifyDate=DATEADD(day,-1,GETDATE());
DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-05 old shift',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);

DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M2', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-06 changed mount',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);
UPDATE #SMTKittingRelease SET ReleaseStatus=2;
DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-07 approved',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);
INSERT #SMTKittingReleaseItem VALUES('R1','111',0,1);
DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-08 repair slot',0,@blocked,0,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);
UPDATE #SMTKittingRelease SET ReleaseStatus=0;
DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-09 pending QA',1,@blocked,0,COUNT(*),N'等待品质点 OK',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);

DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-10 NG other slot',1,@blocked,0,COUNT(*),N'该机台套料未通过',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #SysParameter;
TRUNCATE TABLE #SMTKittingRelease;
TRUNCATE TABLE #SMTKittingReleaseItem;
TRUNCATE TABLE #SMTKittingReleaseLog;
TRUNCATE TABLE #MO;
INSERT #SysParameter VALUES ('SMTKittingGateEnabled','1'),('SMTKittingGateShadowMode','0');
INSERT #MO VALUES ('0010','MO1');
INSERT #SMTKittingRelease VALUES ('R1',1,1,GETDATE(),'M1','MO1','S29_01','B',0);
UPDATE #SysParameter SET ParameterValue='1' WHERE ParameterName='SMTKittingGateShadowMode';
DECLARE @blocked bit=0, @msg nvarchar(500)='';
EXEC #PDA_SMTKittingGateCheck @MOName='10', @MachineNumber='s29-01', @Side='b',
 @SMTMountId='M1', @SLotNO='111', @IsBlocked=@blocked OUTPUT, @BlockMessage=@msg OUTPUT;
INSERT #Results SELECT 'KIT-11 shadow',0,@blocked,1,COUNT(*),N'',@msg
 FROM #SMTKittingReleaseLog WHERE ConfirmSource='SYS_SHADOW';
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');

DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='10', @Moid='MO1', @Side='B', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-01 B bypass',0,@rc,0,COUNT(*),N'验证通过',@msg FROM #SqlProcedureIssueLog;
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');

DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='', @Moid='MO1', @Side='A', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-02 blank order',-1,@rc,0,COUNT(*),N'工单号不能为空',@msg FROM #SqlProcedureIssueLog;
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');

DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='10', @Moid='', @Side='A', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-03 blank order id',-1,@rc,0,COUNT(*),N'工单ID不能为空',@msg FROM #SqlProcedureIssueLog;
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');
DELETE FROM #DCBotMinScan;
DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='10', @Moid='MO1', @Side='A', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-04 no B production',0,@rc,0,COUNT(*),N'验证通过',@msg FROM #SqlProcedureIssueLog;
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');

DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='10', @Moid='MO1', @Side='A', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-05 no qualified check',-1,@rc,0,COUNT(*),N'未进行核验',@msg FROM #SqlProcedureIssueLog;
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');
INSERT #PcbSideCheck VALUES('10',1,0,DATEADD(minute,-241,GETDATE()));
DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='10', @Moid='MO1', @Side='A', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-06 expired check',-1,@rc,0,COUNT(*),N'核验已过期',@msg FROM #SqlProcedureIssueLog;
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');
INSERT #PcbSideCheck VALUES('10',1,0,DATEADD(minute,-239,GETDATE()));
DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='10', @Moid='MO1', @Side='A', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-07 valid check',0,@rc,0,COUNT(*),N'验证通过',@msg FROM #SqlProcedureIssueLog;
GO

TRUNCATE TABLE #DCBotMinScan;
TRUNCATE TABLE #PcbSideCheck;
TRUNCATE TABLE #SqlProcedureIssueLog;
INSERT #DCBotMinScan VALUES ('MO1','B');
INSERT #PcbSideCheck VALUES('10',1,1,GETDATE());
DECLARE @rc int, @msg nvarchar(max)='';
EXEC @rc=#PcbSideCheck_ValidateBeforeLoading @WorkOrder='10', @Moid='MO1', @Side='A', @I_ReturnMessage=@msg OUTPUT;
INSERT #Results SELECT 'PCB-08 canceled check',-1,@rc,0,COUNT(*),N'未进行核验',@msg FROM #SqlProcedureIssueLog;
GO

SELECT Scenario, Expected, Actual, ExpectedLog, ActualLog, ExpectedMessage, ActualMessage,
 CASE WHEN Expected=Actual AND ExpectedLog=ActualLog AND (ExpectedMessage='' OR CHARINDEX(ExpectedMessage,ISNULL(ActualMessage,''))>0)
      THEN 'PASS' ELSE 'FAIL' END AS Result
 FROM #Results ORDER BY Scenario;
IF EXISTS (SELECT 1 FROM #Results WHERE Actual IS NULL OR Expected<>Actual OR ExpectedLog<>ActualLog
 OR (ExpectedMessage<>'' AND CHARINDEX(ExpectedMessage,ISNULL(ActualMessage,''))=0))
 THROW 50001,'SMTPU synthetic assertion failed',1;
GO
