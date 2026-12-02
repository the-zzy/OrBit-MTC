/* ============================================================
 * 需求3：SN 批量查询 MES 并回填 Excel —— 静态事务配套存储过程
 * 库：总装 MES 正式（OrBitXIZC @ 172.16.8.31 / MTCS8030）
 * 过程：dbo.SnBatchQueryDoMethod
 *
 * 两条匹配通道（同时启用，按 SN 合并去重）：
 *   A 整机批号口径（PLAN.md 确认口径）
 *     Lot.LotSN = @SN AND Lot.LotStatus='1' → DataChainAssembly(LotId, IsCancel=0, ItemName=采集项名)
 *   B 采集项 SN 口径（旧工具口径；现场 Excel 给的是板 SN 时也查得到）
 *     DataChainAssembly.CollectSN = @SN  或  CollectSN LIKE '@SN/%'（多码合一：SN/工单号-序号）
 *
 * 输出字段：
 *   订单号   MO.SOName
 *   订单数量 OrderFieldSetting.Quantity（订单数量，不是 MO.MOQtyRequired 工单数量）
 *   生产线体 Workcenter.WorkcenterName
 *   生产时间 DataChainAssembly.AssemblyTime
 *
 * 三地一次查完：
 *   深圳   = 本地表 dbo.*
 *   越南   = [10.254.2.39].OrBitXIZC.dbo.*（链接服务器）
 *   墨西哥 = [10.250.9.38].TV.dbo.*（链接服务器）
 *   链接服务器在 sys.servers 中已确认存在（SQLNCLI），四部分名直连已实测通。
 *
 * 规则：无显式事务；TRY/CATCH 写 SqlProcedureIssueLog；返回 0 / -1；
 *       消息带 ServerMessage: 前缀；空壳 + ALTER，不 DROP。
 *
 * P0 安全：DataChainAssembly / Lot 为 P0。全部走索引等值或前缀 range seek：
 *          Lot.LotSN（IX_Lot_LotSN）、DataChainAssembly.LotId+ItemName+IsCancel
 *          （IX_DataChainAssembly_LotId_Item_IsCancel）、CollectSN（IX_DataChainAssembly_CollectSN）。
 *          禁止裸 TOP、禁止前导通配符、禁止在 P0 表上排序/开窗（去重在临时表上做）。
 * ============================================================ */

IF OBJECT_ID(N'dbo.SnBatchQueryDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SnBatchQueryDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS SnBatchSN; END');
GO

ALTER PROCEDURE [dbo].[SnBatchQueryDoMethod]
    /* ========== 标准接口参数（固定，顺序不可改） ========== */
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
    /* ========== 业务参数（顺序与 MESTxnObjectMethod.TxnParameter 一致） ========== */
    @SnBatchSnList         NVARCHAR(MAX) = '',    -- 待查 SN，换行分隔
    @SnBatchSiteFilter    NVARCHAR(50) = N'ALL' -- ALL / 深圳 / 越南 / 墨西哥
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        /* ---------- 清空分支：回一行空值 ---------- */
        IF UPPER(ISNULL(@I_Sender, N'')) LIKE N'%CLEAR%'
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(100)) AS SnBatchSN,
                   CAST(N'' AS NVARCHAR(100)) AS SnBatchOrderNo,
                   CAST(0 AS DECIMAL(18,2))   AS SnBatchOrderQty,
                   CAST(N'' AS NVARCHAR(100)) AS SnBatchLine,
                   CAST(NULL AS DATETIME)     AS SnBatchTime,
                   CAST(N'' AS NVARCHAR(50))  AS SnBatchSite,
                   CAST(N'' AS NVARCHAR(50))  AS SnBatchStatus;
            SET @I_ReturnMessage = N'ServerMessage:已清空';
            RETURN 0;
        END;

        /* ---------- 解析 SN 列表 ---------- */
        IF OBJECT_ID(N'tempdb..#SN') IS NOT NULL DROP TABLE #SN;
        CREATE TABLE #SN
        (
            RowNo  INT IDENTITY(1,1) NOT NULL,
            SN     NVARCHAR(100) NOT NULL PRIMARY KEY
        );

        INSERT INTO #SN (SN)
        SELECT DISTINCT LTRIM(RTRIM(ISNULL(v.value, N'')))
        FROM   STRING_SPLIT(REPLACE(ISNULL(@SnBatchSnList, N''), CHAR(13), N''), CHAR(10)) v
        WHERE  LTRIM(RTRIM(ISNULL(v.value, N''))) <> N''
          AND  LTRIM(RTRIM(ISNULL(v.value, N''))) NOT LIKE N'%[^A-Za-z0-9\-\.]%';

        IF NOT EXISTS (SELECT 1 FROM #SN)
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(100)) AS SnBatchSN,
                   CAST(N'' AS NVARCHAR(100)) AS SnBatchOrderNo,
                   CAST(0 AS DECIMAL(18,2))   AS SnBatchOrderQty,
                   CAST(N'' AS NVARCHAR(100)) AS SnBatchLine,
                   CAST(NULL AS DATETIME)     AS SnBatchTime,
                   CAST(N'' AS NVARCHAR(50))  AS SnBatchSite,
                   CAST(N'' AS NVARCHAR(50))  AS SnBatchStatus;
            SET @I_ReturnMessage = N'ServerMessage:没有有效的 SN，请重新选择 Excel';
            RETURN 0;
        END;

        /* ---------- 结果表 ---------- */
        IF OBJECT_ID(N'tempdb..#Result') IS NOT NULL DROP TABLE #Result;
        CREATE TABLE #Result
        (
            Id          INT IDENTITY(1,1) NOT NULL,
            SN          NVARCHAR(100) NOT NULL,
            OrderNo     NVARCHAR(100) NULL,
            OrderQty    DECIMAL(18,2)  NULL,
            LineName    NVARCHAR(100) NULL,
            ProdTime    DATETIME       NULL,
            SiteName    NVARCHAR(50)  NOT NULL,
            QueryStatus NVARCHAR(50)  NOT NULL
        );

        /* ---------- 站点配置 ----------
         * 站点清单由 SysParameter '[SN Batch Query Sites]' 控制，缺省只查本库（深圳）。
         * 正式环境要跨库查越南/墨西哥时，把该参数值改成 '深圳,越南,墨西哥'。
         * 参数缺失 → 只查本库；链接服务器在本库不存在 → 该站点跳过。 */
        DECLARE @Site NVARCHAR(50) = ISNULL(NULLIF(LTRIM(RTRIM(@SnBatchSiteFilter)), N''), N'ALL');
        DECLARE @SiteConfig NVARCHAR(400) = N'';

        SELECT @SiteConfig = ISNULL(ParameterValue, N'')
        FROM   dbo.SysParameter WITH(NOLOCK)
        WHERE  ParameterName = N'[SN Batch Query Sites]';

        IF ISNULL(LTRIM(RTRIM(@SiteConfig)), N'') = N''
            SET @SiteConfig = N'深圳';

        DECLARE @Sites TABLE
        (
            Seq        INT IDENTITY(1,1) NOT NULL,
            SiteName   NVARCHAR(50)  NOT NULL,
            Prefix     NVARCHAR(200) NOT NULL,
            ItemName   NVARCHAR(100) NOT NULL,
            LinkServer NVARCHAR(100) NULL,   -- NULL = 本地库；否则为链接服务器名
            Enabled    BIT            NOT NULL
        );

        INSERT INTO @Sites (SiteName, Prefix, ItemName, LinkServer, Enabled)
        VALUES (N'深圳',   N'dbo.',                         N'解码板',                   NULL,        CASE WHEN @Site IN (N'ALL', N'全部', N'深圳')   AND @SiteConfig LIKE N'%深圳%' THEN 1 ELSE 0 END),
               (N'越南',   N'[10.254.2.39].OrBitXIZC.dbo.', N'一体板（解码板与电源板）', N'10.254.2.39', CASE WHEN @Site IN (N'ALL', N'全部', N'越南')   AND @SiteConfig LIKE N'%越南%' THEN 1 ELSE 0 END),
               (N'墨西哥', N'[10.250.9.38].TV.dbo.',         N'解码板',                   N'10.250.9.38', CASE WHEN @Site IN (N'ALL', N'全部', N'墨西哥') AND @SiteConfig LIKE N'%墨西哥%' THEN 1 ELSE 0 END);

        /* ---------- SN 内联清单 ---------- */
        DECLARE @Q        NVARCHAR(10)  = N'''';
        DECLARE @SNInList NVARCHAR(MAX) = N'';
        DECLARE @Sql      NVARCHAR(MAX) = N'';
        DECLARE @Prefix   NVARCHAR(200) = N'';
        DECLARE @Item     NVARCHAR(100) = N'';
        DECLARE @SiteLabel NVARCHAR(50) = N'';
        DECLARE @SiteFailed BIT = 0;
        DECLARE @BatchFrom INT = 1, @BatchTo INT, @LikeOr NVARCHAR(MAX) = N'';

        SELECT @SNInList =
            ISNULL((
                SELECT STUFF((SELECT N', ' + @Q + s.SN + @Q
                              FROM #SN s ORDER BY s.SN
                              FOR XML PATH('')), 1, 2, N'')
            ), N'');

        /* ============================================================
         * 逐站点查询（越南 / 墨西哥走链接服务器，过滤写进远端 SQL）
         * ============================================================ */
        DECLARE @Seq INT = 1;

        WHILE @Seq <= (SELECT ISNULL(MAX(Seq), 0) FROM @Sites)
        BEGIN
            /* 逐站点取配置：先清空再赋值，避免上一轮的值残留 */
            SET @SiteLabel = N'';
            SET @Prefix    = N'';
            SET @Item      = N'';

            SELECT @SiteLabel = SiteName, @Prefix = Prefix, @Item = ItemName
            FROM   @Sites WHERE Seq = @Seq;

            /* 链接服务器在本库不存在 → 跳过该站点（测试环境没有跨库链路时走这里） */
            IF (SELECT LinkServer FROM @Sites WHERE Seq = @Seq) IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM sys.servers WHERE name = (SELECT LinkServer FROM @Sites WHERE Seq = @Seq))
            BEGIN
                SET @Seq = @Seq + 1;
                CONTINUE;
            END;

            IF (SELECT Enabled FROM @Sites WHERE Seq = @Seq) = 1
            BEGIN
                SET @SiteFailed = 0;

                BEGIN TRY
                    /* 通道 A：整机批号口径 */
                    SET @Sql = N'INSERT INTO #Result (SN, OrderNo, OrderQty, LineName, ProdTime, SiteName, QueryStatus)
SELECT l.LotSN, m.SOName, ofs.Quantity, wc.WorkcenterName, dca.AssemblyTime, @SiteLabel, N''命中''
FROM ' + @Prefix + N'DataChainAssembly dca WITH(NOLOCK)
INNER JOIN ' + @Prefix + N'Lot l WITH(NOLOCK) ON l.LotId = dca.LotId AND l.LotStatus = ''1''
LEFT JOIN ' + @Prefix + N'MO m WITH(NOLOCK) ON m.MOId = dca.MOId
LEFT JOIN ' + @Prefix + N'Workcenter wc WITH(NOLOCK) ON wc.WorkcenterId = dca.WorkcenterId
LEFT JOIN (SELECT SOName, MAX(Quantity) AS Quantity FROM ' + @Prefix + N'OrderFieldSetting WITH(NOLOCK) GROUP BY SOName) ofs
       ON ofs.SOName = m.SOName
WHERE dca.IsCancel = 0 AND dca.ItemName = @Item AND l.LotSN IN (' + @SNInList + N');';

                    EXEC sys.sp_executesql @Sql, N'@SiteLabel NVARCHAR(50), @Item NVARCHAR(100)',
                                           @SiteLabel = @SiteLabel, @Item = @Item;

                    /* 通道 B：采集项 SN 等值 */
                    SET @Sql = N'INSERT INTO #Result (SN, OrderNo, OrderQty, LineName, ProdTime, SiteName, QueryStatus)
SELECT CASE WHEN CHARINDEX(''/'', dca.CollectSN) > 0 THEN LEFT(dca.CollectSN, CHARINDEX(''/'', dca.CollectSN) - 1) ELSE dca.CollectSN END,
       m.SOName, ofs.Quantity, wc.WorkcenterName, dca.AssemblyTime, @SiteLabel, N''命中''
FROM ' + @Prefix + N'DataChainAssembly dca WITH(NOLOCK)
LEFT JOIN ' + @Prefix + N'MO m WITH(NOLOCK) ON m.MOId = dca.MOId
LEFT JOIN ' + @Prefix + N'Workcenter wc WITH(NOLOCK) ON wc.WorkcenterId = dca.WorkcenterId
LEFT JOIN (SELECT SOName, MAX(Quantity) AS Quantity FROM ' + @Prefix + N'OrderFieldSetting WITH(NOLOCK) GROUP BY SOName) ofs
       ON ofs.SOName = m.SOName
WHERE dca.IsCancel = 0 AND dca.ItemName = @Item AND dca.CollectSN IN (' + @SNInList + N');';

                    EXEC sys.sp_executesql @Sql, N'@SiteLabel NVARCHAR(50), @Item NVARCHAR(100)',
                                           @SiteLabel = @SiteLabel, @Item = @Item;

                    /* 通道 B：采集项 SN 前缀（多码合一），每 50 个 SN 一批做 range seek */
                    SET @BatchFrom = 1;

                    WHILE @BatchFrom <= (SELECT ISNULL(MAX(RowNo), 0) FROM #SN)
                    BEGIN
                        SET @BatchTo = @BatchFrom + 49;

                        SELECT @LikeOr =
                            ISNULL((
                                SELECT STUFF((SELECT N' OR dca.CollectSN LIKE ' + @Q + s.SN + N'/%' + @Q
                                              FROM #SN s WHERE s.RowNo BETWEEN @BatchFrom AND @BatchTo ORDER BY s.SN
                                              FOR XML PATH('')), 1, 4, N'')
                            ), N'');

                        IF @LikeOr <> N''
                        BEGIN
                            SET @Sql = N'INSERT INTO #Result (SN, OrderNo, OrderQty, LineName, ProdTime, SiteName, QueryStatus)
SELECT CASE WHEN CHARINDEX(''/'', dca.CollectSN) > 0 THEN LEFT(dca.CollectSN, CHARINDEX(''/'', dca.CollectSN) - 1) ELSE dca.CollectSN END,
       m.SOName, ofs.Quantity, wc.WorkcenterName, dca.AssemblyTime, @SiteLabel, N''命中''
FROM ' + @Prefix + N'DataChainAssembly dca WITH(NOLOCK)
LEFT JOIN ' + @Prefix + N'MO m WITH(NOLOCK) ON m.MOId = dca.MOId
LEFT JOIN ' + @Prefix + N'Workcenter wc WITH(NOLOCK) ON wc.WorkcenterId = dca.WorkcenterId
LEFT JOIN (SELECT SOName, MAX(Quantity) AS Quantity FROM ' + @Prefix + N'OrderFieldSetting WITH(NOLOCK) GROUP BY SOName) ofs
       ON ofs.SOName = m.SOName
WHERE dca.IsCancel = 0 AND dca.ItemName = @Item AND (' + @LikeOr + N');';

                            EXEC sys.sp_executesql @Sql, N'@SiteLabel NVARCHAR(50), @Item NVARCHAR(100)',
                                                   @SiteLabel = @SiteLabel, @Item = @Item;
                        END;

                        SET @BatchFrom = @BatchTo + 1;
                    END;
                END TRY
                BEGIN CATCH
                    SET @SiteFailed = 1;

                    BEGIN TRY
                        INSERT INTO dbo.SqlProcedureIssueLog
                            (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, ParamBrief, OrBitUserId, CreateDate)
                        VALUES
                            ('SnBatchQueryDoMethod', N'SQL_EXCEPTION', N'SITE_QUERY', N'站点查询失败：' + @SiteLabel,
                             ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), @SiteLabel, @I_OrBitUserId, GETDATE());
                    END TRY
                    BEGIN CATCH
                    END CATCH;
                END CATCH;

                /* 该站点整体失败：该站点尚未命中的 SN 标「查询失败」，不影响其它站点 */
                IF @SiteFailed = 1
                BEGIN
                    INSERT INTO #Result (SN, OrderNo, OrderQty, LineName, ProdTime, SiteName, QueryStatus)
                    SELECT s.SN, NULL, NULL, NULL, NULL, @SiteLabel, N'查询失败'
                    FROM #SN s
                    WHERE NOT EXISTS (SELECT 1 FROM #Result r2
                                      WHERE r2.SN = s.SN AND r2.SiteName = @SiteLabel);
                END;
            END;

            SET @Seq = @Seq + 1;
        END;

        /* ---------- 去重：同一 SN 优先取「命中」，同状态再取最早一次采集（在临时表上做，不碰 P0 表） ---------- */
        DELETE r
        FROM   #Result r
        JOIN   (SELECT Id, ROW_NUMBER() OVER (PARTITION BY SN
                                              ORDER BY CASE WHEN QueryStatus = N'命中' THEN 1 ELSE 2 END,
                                                       CASE WHEN ProdTime IS NULL THEN 1 ELSE 0 END,
                                                       ProdTime, Id) AS rn
                FROM   #Result) d ON d.Id = r.Id
        WHERE  d.rn > 1;

        /* ---------- 输出：一个 SN 一行（列名全英文，表头走 SysText） ---------- */
        ;WITH R AS
        (
            SELECT  r2.Id, r2.SN, r2.OrderNo, r2.OrderQty, r2.LineName, r2.ProdTime, r2.SiteName, r2.QueryStatus,
                    ROW_NUMBER() OVER (PARTITION BY r2.SN
                                       ORDER BY CASE r2.QueryStatus WHEN N'命中' THEN 1 WHEN N'查询失败' THEN 2 ELSE 3 END,
                                                r2.ProdTime, r2.Id) AS rn
            FROM    #Result r2
        )
        SELECT  s.SN                     AS SnBatchSN,
                ISNULL(R.OrderNo, N'')    AS SnBatchOrderNo,
                ISNULL(R.OrderQty, 0)     AS SnBatchOrderQty,
                ISNULL(R.LineName, N'')   AS SnBatchLine,
                R.ProdTime                AS SnBatchTime,
                ISNULL(R.SiteName, N'')   AS SnBatchSite,
                CASE WHEN R.SN IS NULL THEN N'未查到' ELSE R.QueryStatus END AS SnBatchStatus
        FROM    #SN s
        LEFT JOIN R ON R.SN = s.SN AND R.rn = 1
        ORDER BY SnBatchSN;

        SET @I_ReturnMessage = N'ServerMessage:查询完成，共 ' + CAST((SELECT COUNT(*) FROM #SN) AS NVARCHAR(20)) + N' 个 SN';

        /* 清理临时表 */
        DROP TABLE #Result;
        DROP TABLE #SN;

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        BEGIN TRY
            INSERT INTO dbo.SqlProcedureIssueLog
                (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, ParamBrief, OrBitUserId, CreateDate)
            VALUES
                ('SnBatchQueryDoMethod', N'SQL_EXCEPTION', N'CATCH', N'SN批量查询异常', @ErrNum, @ErrLine, @ErrMsg, @SnBatchSiteFilter, @I_OrBitUserId, GETDATE());
        END TRY
        BEGIN CATCH
        END CATCH;

        SET @I_ReturnMessage = N'ServerMessage:' + @ErrMsg;
        RETURN -1;
    END CATCH
END;
GO

/* ============================================================
 * 站点下拉值列表（页面参数 SiteFilter 用）
 * ============================================================ */
IF OBJECT_ID(N'dbo.SnBatchQuery_SiteList', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SnBatchQuery_SiteList AS BEGIN SET NOCOUNT ON; SELECT N'''' AS SiteName; END');
GO

ALTER PROCEDURE [dbo].[SnBatchQuery_SiteList]
    @QueryParameter NVARCHAR(100) = '',
    @I_OrBitUserId  CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;

    /* 站点清单跟 SysParameter '[SN Batch Query Sites]' 保持一致：缺省只有深圳 */
    DECLARE @SiteConfig NVARCHAR(400) = N'';

    SELECT @SiteConfig = ISNULL(ParameterValue, N'')
    FROM   dbo.SysParameter WITH(NOLOCK)
    WHERE  ParameterName = N'[SN Batch Query Sites]';

    IF ISNULL(LTRIM(RTRIM(@SiteConfig)), N'') = N''
        SET @SiteConfig = N'深圳';

    SELECT t.SiteName
    FROM (VALUES (N'ALL'), (N'深圳'), (N'越南'), (N'墨西哥')) t(SiteName)
    WHERE @SiteConfig LIKE N'%' + t.SiteName + N'%';
END;
GO
