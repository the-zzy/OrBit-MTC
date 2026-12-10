-- 需求：值班/早班排班维护页
-- 过程：Txn_DutyScheduleSave —— 保存两个网格的编辑内容
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 业务参数：
--   @DutyMonth        月份，格式 yyyy-MM
--   @SaturdayPayload  周六值班网格 JSON： [{"d":"2026-12-05","n":"1003439","m":"卓镇宇","k":"备注"}]
--   @EarlyPayload     早班网格 JSON：     [{"d":"2026-12-01","s":"早班","n":"1003439","m":"卓镇宇","k":"备注"}]
--
-- 保存语义：按「网格里没有的行 = 删除」全量覆盖当月。
--   日期在网格里且人员有效 → 新增或更新
--   日期不在网格里（或人员为空）→ 该月这行作废（IsCancel = 1），不物理删除

IF OBJECT_ID(N'dbo.Txn_DutyScheduleSave', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Txn_DutyScheduleSave AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[Txn_DutyScheduleSave]
    @I_Sender             NVARCHAR(200) = '',
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId         CHAR(1) = '1',
    @I_PlugInCommand      VARCHAR(5) = '',
    @I_OrBitUserId        CHAR(12) = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12) = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKId               CHAR(12) = '',
    @I_SourcePKId         CHAR(12) = '',
    @I_ParentPKId         CHAR(12) = '',
    @I_Parameter          NVARCHAR(100) = '',

    @DutyMonth            NVARCHAR(10)   = '',
    @SaturdayPayload      NVARCHAR(MAX) = '',
    @EarlyPayload         NVARCHAR(MAX) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @MonthStart DATE = NULL;
        DECLARE @MonthEnd   DATE = NULL;

        /* 月份参数由客户端传入，格式可能是 yyyy-MM / yyyy-MM-dd / yyyy/MM/dd / 完整时间戳，
           统一解析成当月一号；解析不出就当月。 */
        DECLARE @RawMonth NVARCHAR(40) = LTRIM(RTRIM(ISNULL(@DutyMonth, N'')));
        DECLARE @ParsedDate DATE = NULL;

        IF @RawMonth <> N''
        BEGIN
            SET @ParsedDate = TRY_CONVERT(DATE, @RawMonth, 120);
            IF @ParsedDate IS NULL AND LEN(@RawMonth) >= 7
                SET @ParsedDate = TRY_CONVERT(DATE, SUBSTRING(@RawMonth, 1, 7) + '-01', 120);
            IF @ParsedDate IS NULL AND LEN(@RawMonth) >= 7
                SET @ParsedDate = TRY_CONVERT(DATE, SUBSTRING(@RawMonth, 1, 7) + '-01', 111);
            IF @ParsedDate IS NULL
                SET @ParsedDate = TRY_CONVERT(DATE, SUBSTRING(@RawMonth, 1, 7) + '-01', 112);
        END;

        IF @ParsedDate IS NOT NULL
            SET @MonthStart = DATEFROMPARTS(YEAR(@ParsedDate), MONTH(@ParsedDate), 1);

        IF @MonthStart IS NULL
            SET @MonthStart = DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1);

        SET @MonthEnd = DATEADD(MONTH, 1, @MonthStart);

        /* ---------- 1. 周六值班：解析网格 JSON ---------- */
        DECLARE @Sat TABLE (
            RowNo      INT IDENTITY(1, 1),
            DutyDate   DATE NULL,
            EmployeeNo NVARCHAR(50) NOT NULL,
            EmployeeName NVARCHAR(50) NOT NULL,
            Remark     NVARCHAR(200) NOT NULL
        );

        INSERT INTO @Sat (DutyDate, EmployeeNo, EmployeeName, Remark)
        SELECT COALESCE(TRY_CONVERT(DATE, LTRIM(RTRIM(j.d)), 23),
                        TRY_CONVERT(DATE, LTRIM(RTRIM(j.d)), 111),
                        TRY_CONVERT(DATE, LEFT(LTRIM(RTRIM(j.d)), 10), 120)),
               LTRIM(RTRIM(j.n)),
               LTRIM(RTRIM(j.m)),
               LTRIM(RTRIM(j.k))
        FROM OPENJSON(ISNULL(@SaturdayPayload, N'[]'))
             WITH (d NVARCHAR(20)  '$.d',
                   n NVARCHAR(50)  '$.n',
                   m NVARCHAR(50)  '$.m',
                   k NVARCHAR(200) '$.k') AS j
        WHERE LTRIM(RTRIM(ISNULL(j.d, N''))) <> N''
          AND (LTRIM(RTRIM(ISNULL(j.n, N''))) <> N'' OR LTRIM(RTRIM(ISNULL(j.m, N''))) <> N'');

        /* 工号为准；工号为空时按姓名反查。查不到就是名单外的人，报错 */
        UPDATE s
        SET s.EmployeeNo = u.EmployeeNo,
            s.EmployeeName = u.UserDescription
        FROM @Sat AS s
        OUTER APPLY (
            SELECT TOP 1 u2.EmployeeNo, u2.UserDescription
            FROM dbo.SysUser AS u2 WITH(NOLOCK)
            WHERE LTRIM(RTRIM(u2.EmployeeNo)) IN (N'1003439', N'1003153', N'1003076', N'2061399')
              AND (u2.EmployeeNo = s.EmployeeNo OR (s.EmployeeNo = N'' AND u2.UserDescription = s.EmployeeName))
            ORDER BY u2.EmployeeNo
        ) AS u;

        IF EXISTS (SELECT 1 FROM @Sat WHERE DutyDate IS NULL)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:周六值班排班存在日期格式错误的行';
            RETURN -1;
        END;

        IF EXISTS (
            SELECT 1 FROM @Sat AS s
            WHERE ISNULL(s.EmployeeNo, N'') NOT IN (N'1003439', N'1003153', N'1003076', N'2061399')
        )
        BEGIN
            SELECT @I_ReturnMessage = N'ServerMessage:周六值班排班第 '
                   + CAST((SELECT MIN(s2.RowNo) FROM @Sat AS s2
                           WHERE ISNULL(s2.EmployeeNo, N'') NOT IN (N'1003439', N'1003153', N'1003076', N'2061399')) AS NVARCHAR(10))
                   + N' 行的人员不在固定四人名单内';
            RETURN -1;
        END;

        /* 同一日期出现两行 → 报错 */
        IF EXISTS (SELECT 1 FROM @Sat GROUP BY DutyDate HAVING COUNT(*) > 1)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:周六值班排班同一日期出现多行，请检查';
            RETURN -1;
        END;

        /* 日期不在当月 → 报错 */
        IF EXISTS (SELECT 1 FROM @Sat WHERE DutyDate < @MonthStart OR DutyDate >= @MonthEnd)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:周六值班排班存在不属于当月的日期';
            RETURN -1;
        END;

        /* ---------- 2. 每月早班：解析网格 JSON ---------- */
        DECLARE @Early TABLE (
            RowNo        INT IDENTITY(1, 1),
            ShiftDate    DATE NULL,
            ShiftName    NVARCHAR(20) NOT NULL,
            EmployeeNo   NVARCHAR(50) NOT NULL,
            EmployeeName NVARCHAR(50) NOT NULL,
            Remark       NVARCHAR(200) NOT NULL
        );

        INSERT INTO @Early (ShiftDate, ShiftName, EmployeeNo, EmployeeName, Remark)
        SELECT COALESCE(TRY_CONVERT(DATE, LTRIM(RTRIM(j.d)), 23),
                        TRY_CONVERT(DATE, LTRIM(RTRIM(j.d)), 111),
                        TRY_CONVERT(DATE, LEFT(LTRIM(RTRIM(j.d)), 10), 120)),
               ISNULL(NULLIF(LTRIM(RTRIM(j.s)), N''), N'早班'),
               LTRIM(RTRIM(j.n)),
               LTRIM(RTRIM(j.m)),
               LTRIM(RTRIM(j.k))
        FROM OPENJSON(ISNULL(@EarlyPayload, N'[]'))
             WITH (d NVARCHAR(20)  '$.d',
                   s NVARCHAR(20)  '$.s',
                   n NVARCHAR(50)  '$.n',
                   m NVARCHAR(50)  '$.m',
                   k NVARCHAR(200) '$.k') AS j
        WHERE LTRIM(RTRIM(ISNULL(j.d, N''))) <> N''
          AND (LTRIM(RTRIM(ISNULL(j.n, N''))) <> N'' OR LTRIM(RTRIM(ISNULL(j.m, N''))) <> N'');

        UPDATE e
        SET e.EmployeeNo = u.EmployeeNo,
            e.EmployeeName = u.UserDescription
        FROM @Early AS e
        OUTER APPLY (
            SELECT TOP 1 u2.EmployeeNo, u2.UserDescription
            FROM dbo.SysUser AS u2 WITH(NOLOCK)
            WHERE LTRIM(RTRIM(u2.EmployeeNo)) IN (N'1003439', N'1003153', N'1003076', N'2061399')
              AND (u2.EmployeeNo = e.EmployeeNo OR (e.EmployeeNo = N'' AND u2.UserDescription = e.EmployeeName))
            ORDER BY u2.EmployeeNo
        ) AS u;

        IF EXISTS (SELECT 1 FROM @Early WHERE ShiftDate IS NULL)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:每月早班排班存在日期格式错误的行';
            RETURN -1;
        END;

        IF EXISTS (
            SELECT 1 FROM @Early AS e
            WHERE ISNULL(e.EmployeeNo, N'') NOT IN (N'1003439', N'1003153', N'1003076', N'2061399')
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:每月早班排班存在不在固定四人名单内的人员';
            RETURN -1;
        END;

        IF EXISTS (SELECT 1 FROM @Early GROUP BY ShiftDate, ShiftName HAVING COUNT(*) > 1)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:每月早班排班同一日期同一班次出现多行，请检查';
            RETURN -1;
        END;

        IF EXISTS (SELECT 1 FROM @Early WHERE ShiftDate < @MonthStart OR ShiftDate >= @MonthEnd)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:每月早班排班存在不属于当月的日期';
            RETURN -1;
        END;

        /* ---------- 3. 落库：先更新、再插入、最后把网格里没有的作废 ---------- */

        /* 周六值班：更新已存在的未作废行 */
        UPDATE t
        SET t.EmployeeNo   = s.EmployeeNo,
            t.EmployeeName = s.EmployeeName,
            t.Remark       = s.Remark,
            t.ModifyDate   = GETDATE()
        FROM dbo.SaturdayDutySchedule AS t
        INNER JOIN @Sat AS s ON s.DutyDate = t.DutyDate
        WHERE t.IsCancel = 0;

        /* 周六值班：插入新行 */
        INSERT INTO dbo.SaturdayDutySchedule
        (
            SaturdayDutyScheduleId, DutyDate, EmployeeNo, EmployeeName, Remark,
            CreateDate, ModifyDate, IsCancel
        )
        SELECT dbo.Fn_GetObjectPKId(12, N'SaturdayDutySchedule', NEXT VALUE FOR dbo.SaturdayDutySchedule_PK),
               s.DutyDate, s.EmployeeNo, s.EmployeeName, s.Remark,
               GETDATE(), GETDATE(), 0
        FROM @Sat AS s
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.SaturdayDutySchedule AS t WITH(NOLOCK)
            WHERE t.DutyDate = s.DutyDate AND t.IsCancel = 0
        );

        /* 周六值班：网格里没有的当月行作废 */
        UPDATE t
        SET t.IsCancel = 1, t.ModifyDate = GETDATE()
        FROM dbo.SaturdayDutySchedule AS t
        WHERE t.IsCancel = 0
          AND t.DutyDate >= @MonthStart
          AND t.DutyDate <  @MonthEnd
          AND NOT EXISTS (SELECT 1 FROM @Sat AS s WHERE s.DutyDate = t.DutyDate);

        /* 早班：更新 */
        UPDATE t
        SET t.ShiftName    = e.ShiftName,
            t.EmployeeNo   = e.EmployeeNo,
            t.EmployeeName = e.EmployeeName,
            t.Remark       = e.Remark,
            t.ModifyDate   = GETDATE()
        FROM dbo.MonthlyEarlyShiftSchedule AS t
        INNER JOIN @Early AS e ON e.ShiftDate = t.ShiftDate AND e.ShiftName = t.ShiftName
        WHERE t.IsCancel = 0;

        /* 早班：插入 */
        INSERT INTO dbo.MonthlyEarlyShiftSchedule
        (
            MonthlyEarlyShiftScheduleId, ShiftDate, ShiftName, EmployeeNo, EmployeeName, Remark,
            CreateDate, ModifyDate, IsCancel
        )
        SELECT dbo.Fn_GetObjectPKId(12, N'MonthlyEarlyShiftSchedule', NEXT VALUE FOR dbo.MonthlyEarlyShiftSchedule_PK),
               e.ShiftDate, e.ShiftName, e.EmployeeNo, e.EmployeeName, e.Remark,
               GETDATE(), GETDATE(), 0
        FROM @Early AS e
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.MonthlyEarlyShiftSchedule AS t WITH(NOLOCK)
            WHERE t.ShiftDate = e.ShiftDate AND t.ShiftName = e.ShiftName AND t.IsCancel = 0
        );

        /* 早班：网格里没有的当月行作废 */
        UPDATE t
        SET t.IsCancel = 1, t.ModifyDate = GETDATE()
        FROM dbo.MonthlyEarlyShiftSchedule AS t
        WHERE t.IsCancel = 0
          AND t.ShiftDate >= @MonthStart
          AND t.ShiftDate <  @MonthEnd
          AND NOT EXISTS (
              SELECT 1 FROM @Early AS e
              WHERE e.ShiftDate = t.ShiftDate AND e.ShiftName = t.ShiftName
          );

        SET @I_ReturnMessage = N'ServerMessage:保存成功（周六值班 '
               + CAST((SELECT COUNT(*) FROM @Sat) AS NVARCHAR(10))
               + N' 行，早班 '
               + CAST((SELECT COUNT(*) FROM @Early) AS NVARCHAR(10))
               + N' 行）';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
        (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES
        (
            N'Txn_DutyScheduleSave', N'SQL_EXCEPTION', N'CATCH',
            N'保存排班数据异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + @ErrMsg;
        RETURN -1;
    END CATCH
END;
GO
