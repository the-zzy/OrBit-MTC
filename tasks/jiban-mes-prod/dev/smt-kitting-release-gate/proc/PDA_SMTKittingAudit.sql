-- =============================================
-- Description:	SMT套料检查（比对）_PDA
-- Remark:		本版本只做「扫一次机台号 → 全量比对贴片表与在机上料记录 → 一次输出全部异常」，
--              **只读，不写任何状态表**。
--              状态落库（NG / OK）在建表阶段完成后接入本过程。
--              比对口径（客户确认）：只判断**在机**的料（UnLoadDate IS NULL）。
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingAudit', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingAudit AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingAudit]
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
    @MOName NVARCHAR(50) = '' ,
    @MOId NVARCHAR(12) = '' ,
    @ProductId NVARCHAR(12) = '' ,
    @ProductName NVARCHAR(200) = '' ,
    @Side NVARCHAR(50) = '' ,
    @MachineNumber NVARCHAR(50) = '' ,
    @MachineModel NVARCHAR(50) = '' ,
    @Operator NVARCHAR(100) = '' ,
    @Capacity NVARCHAR(20) = '' ,                -- 产能/小时（页面回填字段）
    @SMTMountName NVARCHAR(100) = '' ,           -- 站位表名称（页面回填字段）
    @KittingMachineNumber NVARCHAR(50) = '' ,    -- 隐藏字段：本次核对的机台号（页面机台号清空后靠它）
    @Command VARCHAR(10) = 'SCAN'
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY

        DECLARE @BeginTime DATETIME = GETDATE();
        DECLARE @SMTMountId NVARCHAR(12) = '';
        DECLARE @SMTMountType NVARCHAR(20) = '';
        DECLARE @WorkcenterId NVARCHAR(12) = '';
        DECLARE @WorkcenterName NVARCHAR(50) = '';
        DECLARE @SlotTotal INT = 0;
        DECLARE @SlotOK INT = 0;
        DECLARE @SlotMiss INT = 0;
        DECLARE @SlotMismatch INT = 0;
        DECLARE @SlotReplace INT = 0;
        DECLARE @SlotDataIssue INT = 0;
        DECLARE @AbnormalCount INT = 0;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        -- 归一化：机台号、面别
        SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));
        SET @Side = UPPER(LTRIM(RTRIM(@Side)));

        -- ⚠️ 机台号写法归一化（现场两种写法混用，Workcenter_Machine 里是下划线）
        --    界面/扫码可能给 "S08 01"（空格），库里是 "S08_01"（下划线）
        --    不统一就一条都对不上，会误判成"全部未扫描"
        SET @MachineNumber = REPLACE(REPLACE(@MachineNumber, ' ', '_'), '-', '_');
        SET @KittingMachineNumber = UPPER(LTRIM(RTRIM(@KittingMachineNumber)));
        SET @KittingMachineNumber = REPLACE(REPLACE(@KittingMachineNumber, ' ', '_'), '-', '_');
        -- 产能/小时、站位表名称一律由服务端现算，不信页面上的残留值
        SET @Capacity = '';
        SET @SMTMountName = '';

        ------------------------------------------------------------
        -- 0. 按钮 → 命令
        --    客户端按「方法名」调用（@I_Sender = MobileObjectMethodName），
        --    而 TxnParameter 不带 Command，所以 @Command 永远是默认值。
        --    这里按方法名把命令定死，否则「点OK放行」会跑成一次核对。
        ------------------------------------------------------------
        IF @I_Sender = 'KittingOK'
            SET @Command = 'OK';
        ELSE IF @I_Sender = 'KittingScan'
            SET @Command = 'SCAN';
        ELSE IF ISNULL(@Command, '') = ''
            SET @Command = 'SCAN';

        -- ⚠️ 页面上的机台号在比对完成后已被清空（需求：回车比对完就清框），
        --    点 OK 时改用隐藏字段 KittingMachineNumber（服务端比对时写进去的）。
        IF @Command = 'OK' AND ISNULL(@KittingMachineNumber, '') <> ''
            SET @MachineNumber = @KittingMachineNumber;

        ------------------------------------------------------------
        -- 0. 命令与入参校验
        ------------------------------------------------------------
        IF @Command <> 'SCAN' AND @Command <> 'OK' AND @Command <> 'QUERY'
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:命令 [' + @Command + N'] 尚未启用，目前只支持 SCAN 比对。';
            RETURN -1;
        END;

        -- 点 OK 时机台号可能已被清空（走隐藏字段兜底），这里不拦
        IF ISNULL(@MachineNumber, '') = '' AND @Command <> 'OK'
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请扫描机台号!';
            RETURN -1;
        END;

        IF ISNULL(@Side, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请选择面别!';
            RETURN -1;
        END;

        IF ISNULL(@MOId, '') = '' AND ISNULL(@MOName, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请先输入工单号!';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 1. 工单 → 工单ID、产品
        --    ⚠️ 只认界面填的**工单号**：客户端可能带着上一次的 MOId/ProductId 残留，
        --    跟着走就会拿别人的工单去查料站表（实测会串到另一张 143 站位的贴片表）。
        --    填了工单号就以工单号为准重查，客户端传的一律丢弃。
        ------------------------------------------------------------
        IF ISNULL(@MOName, '') <> ''
        BEGIN
            SET @MOId = '';       -- 丢掉客户端残留
            SET @ProductId = '';

            SELECT TOP 1
                    @MOId = MO.MOId,
                    @ProductId = MO.ProductId
            FROM    dbo.MO WITH ( NOLOCK )
            WHERE   MO.MOName = @MOName
            OR      MO.MOName = '00' + @MOName;   -- 界面常传去掉前导 00 的 10 位工单号

            IF ISNULL(@MOId, '') = ''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:工单 [' + @MOName + N'] 无效，请检查!';
                RETURN -1;
            END;
        END
        ELSE IF ISNULL(@MOId, '') <> ''
        BEGIN
            -- 只给了工单ID（没有工单号）→ 按 ID 反查产品
            SELECT TOP 1
                    @ProductId = MO.ProductId
            FROM    dbo.MO WITH ( NOLOCK )
            WHERE   MO.MOId = @MOId;
        END;

        -- 工单号回填（界面只传工单号时也要有，用于异常清单的「工单号」列）
        IF ISNULL(@MOName, '') = ''
        BEGIN
            SELECT TOP 1
                    @MOName = MO.MOName
            FROM    dbo.MO WITH ( NOLOCK )
            WHERE   MO.MOId = @MOId;
        END;

        IF ISNULL(@ProductName, '') = ''
        BEGIN
            SELECT TOP 1
                    @ProductName = P.prdname
            FROM    dbo.Product P WITH ( NOLOCK )
            WHERE   P.ProductId = @ProductId;
        END;

        ------------------------------------------------------------
        -- 1.2 班次与重置时点
        --     D 班 07:30~18:30，N 班 18:30~次日 07:30
        --     @ResetTime = 最近一次班次重置时点（软重置判定用）
        ------------------------------------------------------------
        DECLARE @Now DATETIME = GETDATE();
        DECLARE @T0730 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '07:30:00');
        DECLARE @T1830 DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Now), '18:30:00');
        DECLARE @ShiftDate DATE;
        DECLARE @ShiftCode VARCHAR(4);
        DECLARE @ResetTime DATETIME;

        IF @Now >= @T1830
        BEGIN
            SET @ShiftDate = CAST(@Now AS DATE);
            SET @ShiftCode = 'N';
            SET @ResetTime = @T1830;
        END
        ELSE IF @Now >= @T0730
        BEGIN
            SET @ShiftDate = CAST(@Now AS DATE);
            SET @ShiftCode = 'D';
            SET @ResetTime = @T0730;
        END
        ELSE
        BEGIN
            SET @ShiftDate = CAST(DATEADD(DAY, -1, @Now) AS DATE);
            SET @ShiftCode = 'N';
            SET @ResetTime = DATEADD(DAY, -1, @T1830);
        END;

        ------------------------------------------------------------
        -- 1.5 点 OK 分支：异常已清零 → 置放行状态 OK，写流水，闭环同班次未闭环 NG
        ------------------------------------------------------------
        IF @Command = 'OK'
        BEGIN
            DECLARE @OkReleaseId CHAR(12) = '';
            DECLARE @OkAbnormalCount INT = 0;
            DECLARE @OkReleaseStatus INT = 0;

            -- 兜底机台号：页面机台号已清空、隐藏字段也没取到时，
            -- 用本工单+面别最近一次核对记录上的机台号
            IF ISNULL(@MachineNumber, '') = ''
            BEGIN
                SELECT TOP 1 @MachineNumber = R.MachineNumber
                FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
                WHERE   R.MOId = @MOId
                AND     R.Side = @Side
                AND     R.IsCancel = 0
                ORDER BY R.ModifyDate DESC;
            END;

            SELECT TOP 1
                    @OkReleaseId = R.SMTKittingReleaseId,
                    @OkAbnormalCount = R.AbnormalCount,
                    @OkReleaseStatus = R.ReleaseStatus
            FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
            WHERE   R.MOId = @MOId
            AND     R.MachineNumber = @MachineNumber
            AND     R.Side = @Side
            AND     R.IsCancel = 0
            ORDER BY R.ModifyDate DESC;

            IF ISNULL(@OkReleaseId, '') = ''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:该机台尚未做套料核对，无法点 OK。';
                RETURN -1;
            END;

            IF @OkAbnormalCount > 0
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:仍有 ' + CAST(@OkAbnormalCount AS NVARCHAR(10))
                                    + N' 处异常，不能点 OK。请重新核对。';
                RETURN -1;
            END;

            UPDATE  dbo.SMTKittingRelease
            SET     ReleaseStatus = 2,
                    OKTime = GETDATE(),
                    OKOperator = @Operator,
                    ModifyDate = GETDATE()
            WHERE   SMTKittingReleaseId = @OkReleaseId;

            -- 流水：OK
            INSERT INTO dbo.SMTKittingReleaseLog
            (
                MOId, MachineNumber, Side, SMTMountId, ShiftDate, ShiftCode, RoundNo,
                ConfirmSource, ConfirmOperator, ConfirmTime, ResultStatus, StatusBeforeReset, ClosureStatus,
                SlotTotal, SlotOK, SlotMiss, SlotMismatch, SlotReplace, SlotDataIssue, AbnormalCount,
                DurationSec, Remark, CreateDate
            )
            SELECT  @MOId, @MachineNumber, @Side, R.SMTMountId,
                    @ShiftDate, @ShiftCode,
                    ISNULL(( SELECT COUNT(*) + 1
                              FROM dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
                              WHERE   L.MOId = @MOId
                              AND     L.MachineNumber = @MachineNumber
                              AND     L.Side = @Side
                              AND     L.ShiftDate = @ShiftDate
                              AND     L.ConfirmSource = 'EMP' ), 1),
                    'EMP', @Operator, GETDATE(), 2, 0, 0,
                    0, 0, 0, 0, 0, 0, 0,
                    0, N'异常清零，点 OK 放行', GETDATE()
            FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
            WHERE   R.SMTKittingReleaseId = @OkReleaseId;

            -- 同班次未闭环的 NG 行置为已闭环
            UPDATE  dbo.SMTKittingReleaseLog
            SET     ClosureStatus = 2
            WHERE   MOId = @MOId
            AND     MachineNumber = @MachineNumber
            AND     Side = @Side
            AND     ShiftDate = @ShiftDate
            AND     ClosureStatus = 1;

            -- 站位表名称：OK 分支不重查料站表，从放行状态行上的 SMTMountId 反查
            IF ISNULL(@SMTMountName, '') = ''
                SELECT TOP 1 @SMTMountName = SM.SMTMountName
                FROM    dbo.SMTMount SM WITH ( NOLOCK )
                WHERE   SM.SMTMountId = ( SELECT TOP 1 R.SMTMountId
                                          FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
                                          WHERE   R.SMTKittingReleaseId = @OkReleaseId );

            SELECT  @MOName                        AS MOName,
                    @Side                          AS Side,
                    N''                            AS MachineNumber,        -- 机台号输入框保持清空
                    @MachineNumber                 AS KittingMachineNumber, -- 机台号存隐藏字段，点 OK / 异常清单靠它
                    @SMTMountName                  AS SMTMountName,
                    0                              AS SlotTotal,
                    0                              AS SlotOK,
                    0                              AS AbnormalCount,
                    0                              AS SlotDataIssue,
                    0                              AS ReplaceCount,
                    N'已放行'                       AS KittingResult;

            SET @I_ReturnMessage = N'ServerMessage:已点 OK，' + ISNULL(@ProductName, '')
                                + N' + ' + @MOName + N' + ' + @MachineNumber + N'，全部放行。';
            RETURN 0;
        END;

        ------------------------------------------------------------
        -- 2. 机台 → 工作中心、机型（机台号在 SMTMount 上是空的，机型只能从 Workcenter_Machine 取）
        --    ⚠️ 一律按机台号重查，不信客户端传的 @MachineModel/@WorkcenterId：
        --    那是上一次扫描的残留，会把料站表定位到别的机型的表上。
        ------------------------------------------------------------
        SET @MachineModel = '';
        SET @WorkcenterId = '';

        SELECT TOP 1
                @WorkcenterId = WM.WorkcenterId,
                @MachineModel = WM.MachineModel
        FROM    dbo.Workcenter_Machine WM WITH ( NOLOCK )
        WHERE   WM.MachineNumber = @MachineNumber
        AND     ISNULL(WM.IsCancel, 0) = 0;

        SELECT TOP 1
                @WorkcenterName = W.WorkcenterName
        FROM    dbo.Workcenter W WITH ( NOLOCK )
        WHERE   W.WorkcenterId = @WorkcenterId;

        IF ISNULL(@MachineModel, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:机台编号 [' + @MachineNumber + N'] 未维护机型，请检查!';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 3. 定位料站表（贴片表）
        --    优先：工单 + 料号 + 面别 + 机型
        --    退化：机型通用表（MOId 为空）
        ------------------------------------------------------------
        SELECT TOP 1
                @SMTMountId = SM.SMTMountId,
                @SMTMountName = SM.SMTMountName,
                @SMTMountType = SM.SMTType
        FROM    dbo.SMTMount SM WITH ( NOLOCK )
        WHERE   SM.ProductId = @ProductId
        AND     SM.Side = @Side
        AND     SM.MachineModel = @MachineModel
        AND     SM.MOId = @MOId
        AND     SM.IsActivity = 1
        ORDER BY SM.MOId;

        IF ISNULL(@SMTMountId, '') = ''
        BEGIN
            SELECT TOP 1
                    @SMTMountId = SM.SMTMountId,
                    @SMTMountName = SM.SMTMountName,
                    @SMTMountType = SM.SMTType
            FROM    dbo.SMTMount SM WITH ( NOLOCK )
            WHERE   SM.ProductId = @ProductId
            AND     SM.Side = @Side
            AND     SM.MachineModel = @MachineModel
            AND     ISNULL(SM.MOId, '') = ''
            AND     SM.IsActivity = 1
            ORDER BY SM.MOId;
        END;

        IF ISNULL(@SMTMountId, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:没找到产品 [' + ISNULL(@ProductName, '')
                                + N'] 面别 [' + @Side + N'] 机台 [' + @MachineNumber
                                + N'] 对应的料站表，请检查!';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 3.5 产能/小时（口径照旧「SMT 套料检查」：产品 + 面别 + 机型前两位）
        ------------------------------------------------------------
        SELECT TOP 1 @Capacity = CAST(ISNULL(C.StandardCapacity, 0) AS NVARCHAR(20))
        FROM    dbo.SMTCapacity C WITH ( NOLOCK )
        WHERE   C.ProductId = @ProductId
        AND     C.Side = @Side
        AND     LEFT(C.WorkCenterModel, 2) = LEFT(@MachineModel, 2)
        ORDER BY C.SMTCapacityId;

        ------------------------------------------------------------
        -- 4. 取贴片表站位
        ------------------------------------------------------------
        IF OBJECT_ID(N'tempdb..#KitItem') IS NOT NULL DROP TABLE #KitItem;

        CREATE TABLE #KitItem
        (
            Seq            INT IDENTITY(1, 1),
            SMTMountItemId CHAR(12) NOT NULL,
            SLotNO         NVARCHAR(50) NOT NULL,
            LineSequence   INT NOT NULL,
            BOMProductId   CHAR(12) NOT NULL DEFAULT '',
            BOMProductName NVARCHAR(200) NOT NULL DEFAULT '',
            LotProductId   CHAR(12) NOT NULL DEFAULT '',
            LotProductName NVARCHAR(200) NOT NULL DEFAULT '',
            LotSN          NVARCHAR(100) NOT NULL DEFAULT '',
            HasOn          INT NOT NULL DEFAULT 0,
            AbnormalType   INT NOT NULL DEFAULT 0
        );

        INSERT INTO #KitItem (SMTMountItemId, SLotNO, LineSequence, BOMProductId, BOMProductName, HasOn, AbnormalType)
        SELECT  MI.SMTMountItemId,
                MI.SLotNO,
                MI.LineSequence,
                MI.ProductId,
                ISNULL(P.prdname, N''),
                0,
                0
        FROM    dbo.SMTMountItem MI WITH ( NOLOCK )
        LEFT JOIN dbo.Product P WITH ( NOLOCK ) ON P.ProductId = MI.ProductId
        WHERE   MI.SMTMountId = @SMTMountId
        ORDER BY MI.LineSequence;

        SET @SlotTotal = @@ROWCOUNT;

        IF @SlotTotal = 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:料站表 [' + @SMTMountName + N'] 没有站位明细，请检查!';
            RETURN -1;
        END;

        ------------------------------------------------------------
        -- 5. 取本机台本面别的**在机**上料记录（客户确认口径：只看在机）
        --    一个站位可能有多个批号，取最近写入的一条为代表
        ------------------------------------------------------------
        IF OBJECT_ID(N'tempdb..#KitOn') IS NOT NULL DROP TABLE #KitOn;

        CREATE TABLE #KitOn
        (
            SLotNO       NVARCHAR(50) NOT NULL,
            LotProductId CHAR(12) NOT NULL,
            LotSN        NVARCHAR(100) NOT NULL
        );

        INSERT INTO #KitOn (SLotNO, LotProductId, LotSN)
        SELECT  X.SLotNO, ISNULL(X.LotProductId, ''), ISNULL(X.LotSN, '')
        FROM (
                SELECT  L.SLotNO,
                        L.LotProductId,
                        L.LotSN,
                        ROW_NUMBER() OVER ( PARTITION BY L.SLotNO ORDER BY L.CreateDate DESC, L.MOLotOnRecordId DESC ) AS RN
                FROM    dbo.MOLotOnRecord L WITH ( NOLOCK )
                WHERE   L.MOId = @MOId
                AND     UPPER(LTRIM(RTRIM(L.MachineNumber))) = @MachineNumber
                AND     UPPER(LTRIM(RTRIM(L.Side))) = @Side
                AND     L.UnLoadDate IS NULL
             ) X
        WHERE   X.RN = 1;

        -- 把在机记录回填到站位，并判定「正常 / 料号不符」
        UPDATE  K
        SET     K.LotProductId = O.LotProductId,
                K.LotSN = O.LotSN,
                K.HasOn = 1,
                K.AbnormalType = CASE WHEN O.LotProductId = K.BOMProductId THEN 0 ELSE 2 END
        FROM    #KitItem K
        INNER JOIN #KitOn O ON O.SLotNO = K.SLotNO;

        -- 料号不符中，命中替代表（贴片表登记了替代料）的改判为「替代料」
        -- ⚠️ 口径对齐旧的「SMT 套料检查」：替代表里登记过的料是**通过**的，
        --    旧过程只提示「下一站有替代料，请核对料站表」，不判 NG。
        --    所以 3 不计入异常、不写异常明细，只单列计数给现场看用了几个替代料。
        UPDATE  K
        SET     K.AbnormalType = 3
        FROM    #KitItem K
        INNER JOIN #KitOn O ON O.SLotNO = K.SLotNO
        WHERE   K.AbnormalType = 2
        AND     EXISTS ( SELECT  1
                        FROM    dbo.SMTMountItemReplace R WITH ( NOLOCK )
                        WHERE   R.SMTMountItemId = K.SMTMountItemId
                        AND     R.ProductId = O.LotProductId );

        -- 取实扫料号名称
        UPDATE  K
        SET     K.LotProductName = ISNULL(P.prdname, K.LotProductId)
        FROM    #KitItem K
        LEFT JOIN dbo.Product P WITH ( NOLOCK ) ON P.ProductId = K.LotProductId;

        ------------------------------------------------------------
        -- 6. 没有任何在机记录的站位，再分两种
        --    4 = 该站位存在上料记录，但记录缺机台号或面别（数据问题，不计入 NG）
        --    1 = 该站位确实没有上料记录（未扫描，计入 NG）
        ------------------------------------------------------------
        IF OBJECT_ID(N'tempdb..#KitOrphan') IS NOT NULL DROP TABLE #KitOrphan;

        CREATE TABLE #KitOrphan
        (
            SLotNO NVARCHAR(50) NOT NULL
        );

        INSERT INTO #KitOrphan (SLotNO)
        SELECT  L.SLotNO
        FROM    dbo.MOLotOnRecord L WITH ( NOLOCK )
        WHERE   L.MOId = @MOId
        AND     L.UnLoadDate IS NULL
        AND     (
                -- 缺机台号，但面别是本面别：可能是本机台的料，归属存疑
                ( ISNULL(L.MachineNumber, '') = '' AND ISNULL(L.Side, '') <> '' AND UPPER(LTRIM(RTRIM(L.Side))) = @Side )
                -- 缺面别，但机台号是本机台：一定是本机台的料
                OR ( ISNULL(L.Side, '') = '' AND ISNULL(L.MachineNumber, '') <> '' AND UPPER(LTRIM(RTRIM(L.MachineNumber))) = @MachineNumber )
               )
        GROUP BY L.SlotNO;

        UPDATE  K
        SET     K.AbnormalType = 4
        FROM    #KitItem K
        WHERE   K.AbnormalType = 0
        AND     K.HasOn = 0
        AND     EXISTS ( SELECT  1
                        FROM    #KitOrphan O
                        WHERE   O.SLotNO = K.SLotNO );

        -- 剩下的（无在机记录、无孤儿记录）= 未扫描
        UPDATE  K
        SET     K.AbnormalType = 1
        FROM    #KitItem K
        WHERE   K.AbnormalType = 0
        AND     K.HasOn = 0;

        ------------------------------------------------------------
        -- 7. 统计
        ------------------------------------------------------------
        -- 正常数含替代料：替代料是合法上料，和旧「SMT 套料检查」判定一致
        SELECT  @SlotOK         = COUNT(CASE WHEN K.AbnormalType IN ( 0, 3 ) THEN 1 END),
                @SlotMiss       = COUNT(CASE WHEN K.AbnormalType = 1 THEN 1 END),
                @SlotMismatch   = COUNT(CASE WHEN K.AbnormalType = 2 THEN 1 END),
                @SlotReplace    = COUNT(CASE WHEN K.AbnormalType = 3 THEN 1 END),
                @SlotDataIssue  = COUNT(CASE WHEN K.AbnormalType = 4 THEN 1 END)
        FROM    #KitItem K;

        -- 只有「未扫描」「料号不符」算异常；替代料、数据问题都不算
        SET @AbnormalCount = @SlotMiss + @SlotMismatch;

        ------------------------------------------------------------
        -- 8. 落库：放行状态 + 异常明细 + 核对流水
        --    ReleaseStatus：0=已扫描无异常待品质点 OK，1=NG，2=OK
        --    异常明细只写 1/2（真异常），它是门禁的白名单依据；
        --    类型 3（替代料）和 4（记录缺机台/面别）不写明细，只在流水里计数
        ------------------------------------------------------------
        DECLARE @OldReleaseId CHAR(12) = '';
        DECLARE @OldReleaseStatus INT = 0;
        DECLARE @OldModifyDate DATETIME;
        DECLARE @ReleaseId CHAR(12) = '';
        DECLARE @RoundNo INT = 1;

        SELECT TOP 1
                @OldReleaseId = R.SMTKittingReleaseId,
                @OldReleaseStatus = R.ReleaseStatus,
                @OldModifyDate = R.ModifyDate
        FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
        WHERE   R.MOId = @MOId
        AND     R.MachineNumber = @MachineNumber
        AND     R.Side = @Side
        AND     R.IsCancel = 0
        ORDER BY R.ModifyDate DESC;

        -- 2026-12-03 客户口径：**不做定时撤销管控** → 不再按 07:30 / 18:30 补「班次重置」流水。
        -- 核对状态一直有效，直到品质点 OK 或人工撤销（移动事务 SMTKittingCancel）。
        -- 下面这段保留作历史参考（不再执行）：
        -- IF ISNULL(@OldReleaseId, '') <> '' AND ISNULL(@OldModifyDate, '1900-01-01') < @ResetTime
        -- BEGIN
        --     INSERT INTO dbo.SMTKittingReleaseLog
        --     ( MOId, MachineNumber, Side, SMTMountId, ShiftDate, ShiftCode, RoundNo,
        --       ConfirmSource, ConfirmOperator, ConfirmTime, ResultStatus, StatusBeforeReset, ClosureStatus,
        --       SlotTotal, SlotOK, SlotMiss, SlotMismatch, SlotReplace, SlotDataIssue, AbnormalCount,
        --       DurationSec, Remark, CreateDate )
        --     VALUES  ( @MOId, @MachineNumber, @Side, @OldReleaseId, @ShiftDate, @ShiftCode, 0,
        --       'SYS_RESET', 'SYSTEM', GETDATE(), 0, @OldReleaseStatus, 0,
        --       @SlotTotal, @SlotOK, @SlotMiss, @SlotMismatch, @SlotReplace, @SlotDataIssue, @AbnormalCount,
        --       0, N'班次重置', GETDATE() );
        -- END;

        -- 旧状态行作废（历史留在表里，不删）
        IF ISNULL(@OldReleaseId, '') <> ''
        BEGIN
            UPDATE  dbo.SMTKittingRelease
            SET     IsCancel = 1,
                    ModifyDate = GETDATE()
            WHERE   SMTKittingReleaseId = @OldReleaseId;
        END;

        -- 插入新的放行状态行
        SET @ReleaseId = dbo.Fn_GetObjectPKId(12, N'SMTKittingRelease', NEXT VALUE FOR dbo.SMTKittingRelease_PK);

        INSERT INTO dbo.SMTKittingRelease
        (
            SMTKittingReleaseId, MOId, MachineNumber, Side, SMTMountId,
            ReleaseStatus, AbnormalCount, ScanOperator, ScanTime, OKTime, OKOperator,
            IsCancel, CreateDate, ModifyDate
        )
        VALUES  (
            @ReleaseId, @MOId, @MachineNumber, @Side, @SMTMountId,
            CASE WHEN @AbnormalCount > 0 THEN 1 ELSE 0 END, @AbnormalCount,
            @Operator, GETDATE(), NULL, '',
            0, GETDATE(), GETDATE()
        );

        -- 写异常明细（只写真异常 1/2）
        INSERT INTO dbo.SMTKittingReleaseItem
        (
            SMTKittingReleaseItemId, SMTKittingReleaseId, SLotNO, LineSequence,
            BOMProductId, LotProductId, LotSN, AbnormalType,
            IsProcessed, ProcessTime, ProcessOperator, IsCancel, CreateDate, ModifyDate
        )
        SELECT  dbo.Fn_GetObjectPKId(12, N'SMTKittingReleaseItem', NEXT VALUE FOR dbo.SMTKittingReleaseItem_PK),
                @ReleaseId, K.SLotNO, K.LineSequence,
                K.BOMProductId, K.LotProductId, K.LotSN, K.AbnormalType,
                0, NULL, '', 0, GETDATE(), GETDATE()
        FROM    #KitItem K
        WHERE   K.AbnormalType IN ( 1, 2 );

        -- 写核对流水（品质本次扫描）
        SELECT  @RoundNo = COUNT(*) + 1
        FROM    dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
        WHERE   L.MOId = @MOId
        AND     L.MachineNumber = @MachineNumber
        AND     L.Side = @Side
        AND     L.ShiftDate = @ShiftDate
        AND     L.ConfirmSource = 'EMP';

        INSERT INTO dbo.SMTKittingReleaseLog
        (
            MOId, MachineNumber, Side, SMTMountId, ShiftDate, ShiftCode, RoundNo,
            ConfirmSource, ConfirmOperator, ConfirmTime, ResultStatus, StatusBeforeReset, ClosureStatus,
            SlotTotal, SlotOK, SlotMiss, SlotMismatch, SlotReplace, SlotDataIssue, AbnormalCount,
            DurationSec, Remark, CreateDate
        )
        VALUES  (
            @MOId, @MachineNumber, @Side, @SMTMountId, @ShiftDate, @ShiftCode, @RoundNo,
            'EMP', @Operator, GETDATE(),
            CASE WHEN @AbnormalCount > 0 THEN 1 ELSE 3 END, 0,
            CASE WHEN @AbnormalCount > 0 THEN 1 ELSE 0 END,
            @SlotTotal, @SlotOK, @SlotMiss, @SlotMismatch, @SlotReplace, @SlotDataIssue, @AbnormalCount,
            DATEDIFF(SECOND, @BeginTime, GETDATE()),
            CASE WHEN @AbnormalCount > 0 THEN N'扫描发现异常，自动置为不通过' ELSE N'扫描无异常，待品质点 OK 放行' END,
            GETDATE()
        );

        ------------------------------------------------------------
        -- 9. 结果集 1：异常明细（网格）
        --    口径同 MES 静态事务：**先网格、后界面字段**。
        --    类型 3 替代料、类型 4 数据问题都不是异常，不进清单
        ------------------------------------------------------------
        SELECT  @MachineNumber                          AS MachineNumber,
                K.SLotNO                                AS SLotNO,
                @MOName                                 AS MOName,
                ISNULL(K.BOMProductName, N'')            AS BOMProductName,
                CASE
                    WHEN K.AbnormalType = 1 THEN N'未扫描'
                    ELSE ISNULL(K.LotProductName, N'')
                END                                     AS LotProductName
        FROM    #KitItem K
        WHERE   K.AbnormalType IN ( 1, 2 )
        ORDER BY K.LineSequence;

        ------------------------------------------------------------
        -- 9. 结果集 2：界面字段（表头）
        --    只回页面上的字段。多余的列客户端没控件接，会被静默丢掉。
        --    ⚠️ 机台号回传**空串**：需求是"回车比对完就清空机台号输入框"，
        --       真正的机台号另存隐藏字段 KittingMachineNumber（点 OK / 异常清单靠它）。
        ------------------------------------------------------------
        SELECT  @MOName                        AS MOName,
                @Side                          AS Side,
                N''                            AS MachineNumber,        -- 清空机台号输入框
                @MachineNumber                 AS KittingMachineNumber, -- 机台号存隐藏字段
                @SMTMountName                  AS SMTMountName,
                @Capacity                      AS Capacity,
                @SlotTotal                     AS SlotTotal,
                @SlotOK                        AS SlotOK,
                @AbnormalCount                 AS AbnormalCount,
                @SlotDataIssue                 AS SlotDataIssue,
                @SlotReplace                   AS ReplaceCount,
                CASE WHEN @AbnormalCount > 0 THEN N'不通过' ELSE N'通过' END AS KittingResult;

        -- 结论消息带上「料号 + 工单号 + 机器编码」，品质一眼看得出是哪块板子
        SET @I_ReturnMessage = CASE
                                    WHEN @AbnormalCount > 0
                                        THEN N'ServerMessage:套料比对完成，异常 ' + CAST(@AbnormalCount AS NVARCHAR(10))
                                           + N' 处，未通过：' + ISNULL(@ProductName, '') + N' + ' + @MOName
                                           + N' + ' + @MachineNumber + N'。'
                                    WHEN @SlotReplace > 0
                                        THEN N'ServerMessage:套料比对完成，全部正常（其中替代料 ' + CAST(@SlotReplace AS NVARCHAR(10))
                                           + N' 个），' + ISNULL(@ProductName, '') + N' + ' + @MOName
                                           + N' + ' + @MachineNumber + N'，请确认后点 OK。'
                                    ELSE N'ServerMessage:套料比对完成，全部正常，' + ISNULL(@ProductName, '') + N' + '
                                           + @MOName + N' + ' + @MachineNumber + N'，请确认后点 OK。'
                               END;

        DROP TABLE #KitItem;
        DROP TABLE #KitOn;
        DROP TABLE #KitOrphan;

        ------------------------------------------------------------
        -- 8.5 按班推送（新班次第一次作业时，把上一班汇总推到企业微信）
        --     开关 SMTKittingPushEnabled 默认 0（关闭）；关闭时这里一次参数读取就结束。
        --     推送失败不影响本流程（内层 TRY/CATCH 吞掉）。
        ------------------------------------------------------------
        BEGIN TRY
            DECLARE @PushEnabled VARCHAR(10) = ISNULL(( SELECT TOP 1 P.ParameterValue
                                                         FROM   dbo.SysParameter P WITH ( NOLOCK )
                                                         WHERE  P.ParameterName = 'SMTKittingPushEnabled' ), '0');

            IF @PushEnabled = '1'
            BEGIN
                DECLARE @PrevShiftDate DATE;
                DECLARE @PrevShiftCode VARCHAR(4);

                IF DATEPART(HOUR, @ResetTime) = 7
                BEGIN
                    SET @PrevShiftDate = DATEADD(DAY, -1, CAST(@ResetTime AS DATE));
                    SET @PrevShiftCode = 'N';
                END
                ELSE
                BEGIN
                    SET @PrevShiftDate = CAST(@ResetTime AS DATE);
                    SET @PrevShiftCode = 'D';
                END;

                -- 只推一次：靠 SMTKittingReleaseLog 里的 SYS_PUSH 标记行判断
                -- 上一班一条记录都没有 → 本班没有可推送内容，直接跳过
                IF NOT EXISTS ( SELECT 1
                                FROM   dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
                                WHERE  L.ConfirmSource = 'SYS_PUSH'
                                AND    L.ShiftDate = @PrevShiftDate
                                AND    L.ShiftCode = @PrevShiftCode )
                AND EXISTS ( SELECT 1
                             FROM   dbo.SMTKittingReleaseLog L WITH ( NOLOCK )
                             WHERE  L.ConfirmSource <> 'SYS_PUSH'
                             AND    L.ShiftDate = @PrevShiftDate
                             AND    L.ShiftCode = @PrevShiftCode )
                BEGIN
                    EXEC dbo.PDA_SMTKittingShiftPushDoMethod
                            @BeginDate = @PrevShiftDate,
                            @EndDate = @PrevShiftDate,
                            @ShiftCode = @PrevShiftCode;
                END;
            END;
        END TRY
        BEGIN CATCH
            -- 推送异常不打断核对流程
        END CATCH;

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
            'PDA_SMTKittingAudit',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'SMT套料检查比对异常',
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
