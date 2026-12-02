-- =============================================
-- Description: PCN 锁定批号 —— 企业微信群推送（群消息 + @ 对应人员）
-- Remark: 2026-12-01 上线，配合「PCN 变更首件锁定批号在总装上线扫描时群推送」需求。
--        调用方：dbo.Txn_AssyUpLineScanX（AUPS / AUPS2 / Assy UpLineScanX 静态事务的扫描方法 02）
--        触发点：扫描命中 dbo.PCNFirstArticle_Lock 且 IsLocked = 1 的批号时。
--
--        推送内容按需求模板：
--            中兴PCN变更首件总装上线锁定通知
--            事件类型：批号锁定禁止总装上线扫描
--            批号 / 订单号 / 工单号 / 锁定原因 / 总装扫描时间
--            请尽快处理！@工号
--
--        @人员来源（两路合并去重）：
--            ① 锁定人工号：跨库取基板 [172.16.9.111].[OrBitXIZC].[dbo].[PCNFirstArticle].LockPersonNumber
--            ② 固定责任人工号：SysParameter 'PCNLockPushWorkCodes'（逗号分隔，可空）
--
--        参数（SysParameter，通信库）：
--            PCNLockPushEnabled    '1'=启用（缺省 0，不配则完全不推）
--            PCNLockPushWXKey      群机器人 Key
--            PCNLockPushWorkCodes  固定 @ 工号列表（逗号分隔）
--            PCNLockPushIntervalMin 防重窗口（分钟），同批号窗口内不重复推；缺省 30
--
--        防重：推送成功后写 dbo.PCNFirstArticle_Lock.LastPushDate。
--        本过程只做提醒，失败不阻断产线扫描 —— 异常一律吞掉并写 SqlProcedureIssueLog。
-- =============================================

IF OBJECT_ID(N'dbo.PCN_Lock_SendWXPush', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PCN_Lock_SendWXPush AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PCN_Lock_SendWXPush]
    @LotSN    NVARCHAR(100) = '',   --被锁批号（镜像表 LotSN）
    @SOName   NVARCHAR(50)  = '',   --基板订单号
    @MOName   NVARCHAR(200) = '',   --基板工单号
    @ScanTime DATETIME      = NULL  --总装扫描时间
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @Enabled VARCHAR(10) = '';
        DECLARE @WXKey VARCHAR(100) = '';
        DECLARE @FixedCodes VARCHAR(500) = '';
        DECLARE @IntervalMin INT = 30;
        DECLARE @LockPerson VARCHAR(50) = '';
        DECLARE @AllCodes VARCHAR(500) = '';
        DECLARE @WXMsg NVARCHAR(MAX) = '';
        DECLARE @WXReturn NVARCHAR(100) = '';
        DECLARE @WXResult INT = 0;
        DECLARE @Codes NVARCHAR(MAX) = '';

        -- ① 开关与参数
        SELECT @Enabled = ISNULL(MAX(ParameterValue), '')
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushEnabled';

        IF ISNULL(@Enabled, '') <> '1'
            RETURN 0;

        SELECT @WXKey = ISNULL(MAX(ParameterValue), '')
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushWXKey';

        IF ISNULL(@WXKey, '') = ''
            RETURN 0;

        SELECT @FixedCodes = ISNULL(MAX(ParameterValue), '')
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushWorkCodes';

        SELECT @IntervalMin = ISNULL(TRY_CONVERT(INT, MAX(ParameterValue)), 30)
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushIntervalMin';

        IF ISNULL(@IntervalMin, 0) <= 0
            SET @IntervalMin = 30;

        IF ISNULL(@LotSN, '') = ''
            RETURN 0;

        -- ② 防重：窗口内已推过则跳过
        IF EXISTS ( SELECT 1
                    FROM   dbo.PCNFirstArticle_Lock WITH ( NOLOCK )
                    WHERE  LotSN = @LotSN
                           AND ISNULL(IsLocked, 0) = 1
                           AND LastPushDate IS NOT NULL
                           AND LastPushDate > DATEADD(MINUTE, -@IntervalMin, GETDATE()) )
            RETURN 0;

        -- ③ @人员：锁定人工号（跨库）+ 固定责任人工号
        BEGIN TRY
            SELECT @LockPerson = ISNULL(MAX(ISNULL(LTRIM(RTRIM(p.LockPersonNumber)), '')), '')
            FROM   [172.16.9.111].[OrBitXIZC].[dbo].[PCNFirstArticle] p
            WHERE  p.LotSN = @LotSN
                   AND ISNULL(p.Iscancel, 0) = 0
                   AND ISNULL(p.IsLocked, 0) = 1;
        END TRY
        BEGIN CATCH
            -- 跨库不通：只 @ 固定名单，不阻断
            SET @LockPerson = '';
        END CATCH;

        SET @AllCodes = '';
        IF ISNULL(@LockPerson, '') <> ''
            SET @AllCodes = @LockPerson;

        IF ISNULL(@FixedCodes, '') <> ''
        BEGIN
            IF ISNULL(@AllCodes, '') = ''
                SET @AllCodes = @FixedCodes;
            ELSE
                SET @AllCodes = @AllCodes + ',' + @FixedCodes;
        END;

        -- ④ 消息正文
        SET @ScanTime = ISNULL(@ScanTime, GETDATE());

        SET @WXMsg =
            N'中兴PCN变更首件总装上线锁定通知' + CHAR(10) + CHAR(10) +
            N'事件类型：批号锁定禁止总装上线扫描' + CHAR(10) +
            N'批号：' + ISNULL(@LotSN, '') + CHAR(10) +
            N'订单号：' + ISNULL(@SOName, '') + CHAR(10) +
            N'工单号：' + ISNULL(@MOName, '') + CHAR(10) +
            N'锁定原因：中兴PCN首件未送客户检验' + CHAR(10) +
            N'总装扫描时间：' + CONVERT(NVARCHAR(19), @ScanTime, 120) + CHAR(10) +
            N'请尽快处理！';

        -- 正文带上 @工号 文本（便于群里直接看到要通知谁），去重后按逗号拼接
        IF ISNULL(@AllCodes, '') <> ''
        BEGIN
            DECLARE @CodeList TABLE (Code VARCHAR(50) NOT NULL PRIMARY KEY);

            INSERT INTO @CodeList (Code)
            SELECT DISTINCT LTRIM(RTRIM(s.Value))
            FROM   STRING_SPLIT(@AllCodes, ',') s
            WHERE  LTRIM(RTRIM(s.Value)) <> '';

            -- ⚠️ STUFF 的第一个参数是被删掉的「分隔符」：这里必须用逗号分隔，
            --    若直接把 '@' 放在元素开头，STUFF 会把 '@' 当分隔符删掉（正文只剩裸工号）
            SELECT @Codes = STUFF((
                SELECT N',@' + t.Code
                FROM   @CodeList t
                ORDER  BY t.Code
                FOR XML PATH(N''), TYPE
            ).value(N'.', N'NVARCHAR(MAX)'), 1, 1, N'');

            SET @WXMsg = @WXMsg + @Codes;
        END;

        -- ⑤ 推送（@Workcode 由 OA 中转服务转成企微 @人）
        EXEC @WXResult = dbo.API_SendWXGroupMsg
                @Key = @WXKey,
                @Msg = @WXMsg,
                @Workcode = @AllCodes,
                @Type = 'text',
                @ReturnMessage = @WXReturn OUTPUT;

        -- ⑥ 记推送时间（防重）
        IF @WXResult = 0
        BEGIN
            UPDATE dbo.PCNFirstArticle_Lock
            SET    LastPushDate = GETDATE()
            WHERE  LotSN = @LotSN
                   AND ISNULL(IsLocked, 0) = 1;
        END;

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
            N'PCN_Lock_SendWXPush',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'PCN锁定批号群推送异常',
            @ErrNum,
            @ErrLine,
            @ErrMsg,
            NULL
        );

        -- 只提醒不阻断：吞掉异常，产线扫描照常
        RETURN 0;
    END CATCH
END;
GO
