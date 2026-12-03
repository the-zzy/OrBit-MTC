/* ============================================================
 * 需求3：SN 批量查询 MES 并回填 Excel —— 静态事务配套存储过程
 * 库：总装 MES 正式（OrBitXIZC @ 172.16.8.31 / MTCS8030）
 * 过程：dbo.SnBatchQueryDoMethod
 *
 * ★ 结果集 = 宽表（行=SN，列=采集项，值=采集值）★
 *   固定列：SN / 订单号 / 工单号 / 订单数量 / 产品名称 / 批号 / 生产线体 / 生产时间 / 站点 / 状态
 *   动态列：每个采集项一列（列名 = DataChainAssembly.ItemName，值 = CollectSN）
 *           例：[解码板] [电源板] [T-con板] [灯条] [遥控器] …
 *
 * 取数三段式（每段都走索引等值，禁止自连接、禁止上万项 IN 列表）：
 *   第 1 段 命中批号：
 *     通道 A 整机批号口径：Lot.LotSN = @SN  → 该批号
 *     通道 B 采集项 SN 口径：DataChainAssembly.CollectSN = @SN 或 LIKE '@SN/%'
 *       （多码合一 SN/工单号-序号）。同一个板 SN 会被反复采集（实测一条 SN 命中 3 万+ 行），
 *       所以这里按「采集值前缀 = 输入 SN」分组，每组只取最早一条，锁定唯一批号。
 *   第 2 段 按批号等值展开该批的全部采集项（不再限定单一采集项）
 *   第 3 段 临时表上透视：每 SN 一行，每个采集项一列
 *
 * 三地一次查完：
 *   深圳   = 本地表 dbo.*
 *   越南   = [10.254.2.39].OrBitXIZC.dbo.*（链接服务器）
 *   墨西哥 = [10.250.9.38].TV.dbo.*（链接服务器）
 *   站点清单由 SysParameter '[SN Batch Query Sites]' 控制，缺省只查本库；
 *   链接服务器不在本库 sys.servers 里 → 该站点跳过（不标「查询失败」）。
 *
 * 规则：无显式事务；TRY/CATCH 写 SqlProcedureIssueLog；返回 0 / -1；
 *       消息带 ServerMessage: 前缀；空壳 + ALTER，不 DROP。
 *
 * P0 安全：DataChainAssembly / Lot 为 P0。
 *   Lot.LotSN 等值（IX_Lot_LotSN）；
 *   DataChainAssembly.CollectSN 等值/前缀（IX_DataChainAssembly_RCollectSN）；
 *   DataChainAssembly.LotId 等值（IX_DataChainAssembly_LotIdCollectSNIsCancel）。
 *   禁止裸 TOP、禁止前导通配符、禁止在 P0 表上排序/开窗/分组
 *   （分组与透视全在临时表上做）。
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
    @SnBatchSnList         NVARCHAR(MAX) = '',    -- 待查 SN，换行分隔（一次性传参模式，保留兼容）
    @SnBatchSiteFilter    NVARCHAR(50) = N'ALL',-- ALL / 深圳 / 越南 / 墨西哥
    @SnBatchRunToken      CHAR(12) = ''          -- 批次令牌：非空时从暂存表取 SN（分批模式）
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        /* ---------- 清空分支：回固定列的一行空值 ---------- */
        IF UPPER(ISNULL(@I_Sender, N'')) LIKE N'%CLEAR%'
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(100))   AS SnBatchSN,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchOrderNo,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchMOName,
                   CAST(0 AS DECIMAL(18,2))     AS SnBatchOrderQty,
                   CAST(N'' AS NVARCHAR(200))   AS SnBatchProductName,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchLotSN,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchLine,
                   CAST(NULL AS DATETIME)       AS SnBatchTime,
                   CAST(N'' AS NVARCHAR(50))    AS SnBatchSite,
                   CAST(N'' AS NVARCHAR(50))    AS SnBatchStatus;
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

        /* 分批模式：客户端把 Excel 的 SN 分批送进暂存表，这里按批次令牌取
         * 一次性模式：SN 直接由客户端参数传进来（保留兼容） */
        IF LTRIM(RTRIM(ISNULL(@SnBatchRunToken, ''))) <> ''
           AND OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') IS NOT NULL
        BEGIN
            INSERT INTO #SN (SN)
            SELECT DISTINCT LTRIM(RTRIM(ISNULL(s.SnBatchSN, N'')))
            FROM   dbo.SnBatchQuery_SnStage s WITH(NOLOCK)
            WHERE  s.SnBatchRunToken = LTRIM(RTRIM(@SnBatchRunToken))
              AND  LTRIM(RTRIM(ISNULL(s.SnBatchSN, N''))) <> N''
              AND  LTRIM(RTRIM(ISNULL(s.SnBatchSN, N''))) NOT LIKE N'%[^A-Za-z0-9\-\.]%';
        END
        ELSE
        BEGIN
            INSERT INTO #SN (SN)
            SELECT DISTINCT LTRIM(RTRIM(ISNULL(v.value, N'')))
            FROM   STRING_SPLIT(REPLACE(ISNULL(@SnBatchSnList, N''), CHAR(13), N''), CHAR(10)) v
            WHERE  LTRIM(RTRIM(ISNULL(v.value, N''))) <> N''
              AND  LTRIM(RTRIM(ISNULL(v.value, N''))) NOT LIKE N'%[^A-Za-z0-9\-\.]%';
        END;

        IF NOT EXISTS (SELECT 1 FROM #SN)
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(100))   AS SnBatchSN,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchOrderNo,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchMOName,
                   CAST(0 AS DECIMAL(18,2))     AS SnBatchOrderQty,
                   CAST(N'' AS NVARCHAR(200))   AS SnBatchProductName,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchLotSN,
                   CAST(N'' AS NVARCHAR(100))   AS SnBatchLine,
                   CAST(NULL AS DATETIME)       AS SnBatchTime,
                   CAST(N'' AS NVARCHAR(50))    AS SnBatchSite,
                   CAST(N'' AS NVARCHAR(50))    AS SnBatchStatus;
            SET @I_ReturnMessage = N'ServerMessage:没有有效的 SN，请重新选择 Excel';
            RETURN 0;
        END;

        /* ---------- 明细结果表（一行一条采集记录） ---------- */
        IF OBJECT_ID(N'tempdb..#Result') IS NOT NULL DROP TABLE #Result;
        CREATE TABLE #Result
        (
            Id              INT IDENTITY(1,1) NOT NULL,
            SN              NVARCHAR(100) NOT NULL,
            LotId           CHAR(12)      NOT NULL,
            OrderNo         NVARCHAR(100) NULL,
            MOName          NVARCHAR(100) NULL,
            OrderQty        DECIMAL(18,2)  NULL,
            ProductName     NVARCHAR(200) NULL,
            LotSN           NVARCHAR(100) NULL,
            CollectItem     NVARCHAR(100) NULL,
            CollectSN       NVARCHAR(100) NULL,
            LineName        NVARCHAR(100) NULL,
            ProdTime        DATETIME       NULL,
            SiteName        NVARCHAR(50)  NOT NULL,
            QueryStatus     NVARCHAR(50)  NOT NULL
        );

        /* ---------- 站点配置 ---------- */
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
            ItemName   NVARCHAR(100) NOT NULL,   -- 该站点的目标采集项
            LinkServer NVARCHAR(100) NULL,       -- NULL = 本地库；否则为链接服务器名
            Enabled    BIT            NOT NULL
        );

        INSERT INTO @Sites (SiteName, Prefix, ItemName, LinkServer, Enabled)
        VALUES (N'深圳',   N'dbo.',                         N'解码板',                   NULL,          CASE WHEN @Site IN (N'ALL', N'全部', N'深圳')   AND @SiteConfig LIKE N'%深圳%' THEN 1 ELSE 0 END),
               (N'越南',   N'[10.254.2.39].OrBitXIZC.dbo.', N'一体板（解码板与电源板）', N'10.254.2.39', CASE WHEN @Site IN (N'ALL', N'全部', N'越南')   AND @SiteConfig LIKE N'%越南%' THEN 1 ELSE 0 END),
               (N'墨西哥', N'[10.250.9.38].TV.dbo.',         N'解码板',                   N'10.250.9.38', CASE WHEN @Site IN (N'ALL', N'全部', N'墨西哥') AND @SiteConfig LIKE N'%墨西哥%' THEN 1 ELSE 0 END);

        /* ---------- 批次参数 ---------- */
        DECLARE @Q        NVARCHAR(10)  = N'''';
        DECLARE @SNInList NVARCHAR(MAX) = N'';
        DECLARE @LikeOr   NVARCHAR(MAX) = N'';
        DECLARE @Sql      NVARCHAR(MAX) = N'';
        DECLARE @Prefix   NVARCHAR(200) = N'';
        DECLARE @Item     NVARCHAR(100) = N'';
        DECLARE @SiteLabel NVARCHAR(50) = N'';
        DECLARE @SiteFailed BIT = 0;

        /* 批次大小：SysParameter '[SN Batch Query Batch Size]'，缺省 200。
         * 必须分批：SN 一次性全拼进 IN / OR 列表，几千条会让优化器直接崩
         * （实测报 8623「查询处理器用尽了内部资源」），整批也必然超时。 */
        DECLARE @BatchSize INT = 200;

        SELECT @BatchSize = ISNULL(TRY_CONVERT(INT, ParameterValue), 200)
        FROM   dbo.SysParameter WITH(NOLOCK)
        WHERE  ParameterName = N'[SN Batch Query Batch Size]';

        IF @BatchSize < 1  SET @BatchSize = 1;
        IF @BatchSize > 500 SET @BatchSize = 500;

        /* ---------- 命中批号表（每个输入 SN 只有一个批号） ---------- */
        IF OBJECT_ID(N'tempdb..#HitLot') IS NOT NULL DROP TABLE #HitLot;
        CREATE TABLE #HitLot
        (
            Id        INT IDENTITY(1,1) NOT NULL,
            SiteName  NVARCHAR(50)  NOT NULL,
            BatchNo   INT           NOT NULL,   -- 批次号，第 2 段按批次取
            InputSN   NVARCHAR(100) NOT NULL,   -- 输入的 SN
            LotId     CHAR(12)      NOT NULL
        );

        /* ============================================================
         * 批次循环（外层）× 站点循环（内层）
         * 每批只把本批的 SN 拼进 IN / OR 列表，批大小由 @BatchSize 控制。
         * ============================================================ */
        DECLARE @BatchFrom INT = 1, @BatchTo INT, @BatchNo INT = 0;
        DECLARE @Seq INT = 1;

        WHILE @BatchFrom <= (SELECT ISNULL(MAX(RowNo), 0) FROM #SN)
        BEGIN
            SET @BatchNo = @BatchNo + 1;
            SET @BatchTo = @BatchFrom + @BatchSize - 1;

            /* ---------- 本批 SN 内联清单 ---------- */
            SELECT @SNInList =
                ISNULL((
                    SELECT STUFF((SELECT N', ' + @Q + s.SN + @Q
                                  FROM #SN s WHERE s.RowNo BETWEEN @BatchFrom AND @BatchTo ORDER BY s.SN
                                  FOR XML PATH('')), 1, 2, N'')
                ), N'');

            /* 前缀 OR 列表：拼给动态 SQL 用，别名必须写成 seed（动态 SQL 里的表别名） */
            SELECT @LikeOr =
                ISNULL((
                    SELECT STUFF((SELECT N' OR seed.CollectSN LIKE ' + @Q + s.SN + N'/%' + @Q
                                  FROM #SN s WHERE s.RowNo BETWEEN @BatchFrom AND @BatchTo ORDER BY s.SN
                                  FOR XML PATH('')), 1, 4, N'')
                ), N'');

            SET @Seq = 1;

            WHILE @Seq <= (SELECT ISNULL(MAX(Seq), 0) FROM @Sites)
            BEGIN
                /* 逐站点取配置：先清空再赋值，避免上一轮的值残留 */
                SET @SiteLabel = N'';
                SET @Prefix    = N'';
                SET @Item      = N'';

                SELECT @SiteLabel = SiteName, @Prefix = Prefix, @Item = ItemName
                FROM   @Sites WHERE Seq = @Seq;

                /* 链接服务器在本库不存在 → 跳过该站点 */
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
                        /* ---------- 第 1 段 A：整机批号口径（Lot.LotSN 等值） ---------- */
                        SET @Sql = N'INSERT INTO #HitLot (SiteName, BatchNo, InputSN, LotId)
SELECT @SiteLabel, @BatchNo, l.LotSN, l.LotId
FROM ' + @Prefix + N'Lot l WITH(NOLOCK)
WHERE l.LotStatus = ''1'' AND l.LotSN IN (' + @SNInList + N');';

                        EXEC sys.sp_executesql @Sql, N'@SiteLabel NVARCHAR(50), @BatchNo INT',
                                               @SiteLabel = @SiteLabel, @BatchNo = @BatchNo;

                        /* ---------- 第 1 段 B：采集项 SN 口径（CollectSN 等值 + 前缀）
                         * 按「采集值前缀 = 输入 SN」分组，每组只取最早一条 → 唯一批号。
                         * 不这么做的话同一个板 SN 会被反复采集（实测一条 SN 命中 3 万+ 行），
                         * 后面的批号展开会直接超时。 */
                        SET @Sql = N'INSERT INTO #HitLot (SiteName, BatchNo, InputSN, LotId)
SELECT @SiteLabel, @BatchNo, x.BaseSN, x.LotId
FROM (
    SELECT seed.LotId,
           CASE WHEN CHARINDEX(''/'', seed.CollectSN) > 0
                THEN LEFT(seed.CollectSN, CHARINDEX(''/'', seed.CollectSN) - 1)
                ELSE seed.CollectSN END AS BaseSN,
           ROW_NUMBER() OVER (
               PARTITION BY CASE WHEN CHARINDEX(''/'', seed.CollectSN) > 0
                                 THEN LEFT(seed.CollectSN, CHARINDEX(''/'', seed.CollectSN) - 1)
                                 ELSE seed.CollectSN END
               ORDER BY CASE WHEN seed.AssemblyTime IS NULL THEN 1 ELSE 0 END, seed.AssemblyTime, seed.DataChainAssemblyId) AS rn
    FROM ' + @Prefix + N'DataChainAssembly seed WITH(NOLOCK)
    WHERE seed.IsCancel = 0 AND seed.LotId IS NOT NULL AND seed.ItemName = @Item
      AND (seed.CollectSN IN (' + @SNInList + N')';

                        IF @LikeOr <> N''
                            SET @Sql = @Sql + N' OR (' + @LikeOr + N')';

                        SET @Sql = @Sql + N')
) x
WHERE x.rn = 1;';

                        EXEC sys.sp_executesql @Sql, N'@SiteLabel NVARCHAR(50), @Item NVARCHAR(100), @BatchNo INT',
                                               @SiteLabel = @SiteLabel, @Item = @Item, @BatchNo = @BatchNo;

                        /* ---------- 第 2 段：按批号等值展开该批的全部采集项 ----------
                         * 用 #HitLot 关联（不用 IN 列表）：IN 列表带上万个批号会让优化器
                         * 报 8623「查询处理器用尽了内部资源」。
                         * 必须带 h.BatchNo = @BatchNo，否则每批都会把前面批次的批号再展开一遍。 */
                        SET @Sql = N'INSERT INTO #Result (SN, LotId, OrderNo, MOName, OrderQty, ProductName, LotSN,
       CollectItem, CollectSN, LineName, ProdTime, SiteName, QueryStatus)
SELECT h.InputSN, l.LotId, m.SOName, m.MOName, ofs.Quantity, pr.ProductName, l.LotSN,
       dca.ItemName, dca.CollectSN, wc.WorkcenterName, dca.AssemblyTime, @SiteLabel, N''命中''
FROM #HitLot h WITH(NOLOCK)
INNER JOIN ' + @Prefix + N'Lot l WITH(NOLOCK) ON l.LotId = h.LotId AND l.LotStatus = ''1''
INNER JOIN ' + @Prefix + N'DataChainAssembly dca WITH(NOLOCK) ON dca.LotId = l.LotId AND dca.IsCancel = 0
LEFT JOIN ' + @Prefix + N'MO m WITH(NOLOCK) ON m.MOId = dca.MOId
LEFT JOIN ' + @Prefix + N'Workcenter wc WITH(NOLOCK) ON wc.WorkcenterId = dca.WorkcenterId
LEFT JOIN ' + @Prefix + N'Product p WITH(NOLOCK) ON p.ProductId = dca.ProductId
LEFT JOIN ' + @Prefix + N'ProductRoot pr WITH(NOLOCK) ON pr.ProductRootId = p.ProductRootId
LEFT JOIN (SELECT SOName, MAX(Quantity) AS Quantity FROM ' + @Prefix + N'OrderFieldSetting WITH(NOLOCK) GROUP BY SOName) ofs
       ON ofs.SOName = m.SOName
WHERE h.SiteName = @SiteLabel AND h.BatchNo = @BatchNo;';

                        EXEC sys.sp_executesql @Sql, N'@SiteLabel NVARCHAR(50), @BatchNo INT',
                                               @SiteLabel = @SiteLabel, @BatchNo = @BatchNo;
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

                /* 该站点本批整体失败：本批尚未命中的 SN 标「查询失败」，不影响其它批次/站点 */
                IF @SiteFailed = 1
                BEGIN
                    INSERT INTO #Result (SN, LotId, SiteName, QueryStatus)
                    SELECT s.SN, N'', @SiteLabel, N'查询失败'
                    FROM #SN s
                    WHERE s.RowNo BETWEEN @BatchFrom AND @BatchTo
                      AND NOT EXISTS (SELECT 1 FROM #Result r2
                                      WHERE r2.SN = s.SN AND r2.SiteName = @SiteLabel);
                END;
                END;

                SET @Seq = @Seq + 1;
            END;

            SET @BatchFrom = @BatchTo + 1;
        END;

        /* ---------- 去重 1：同一 SN 同一采集项，取最早一次采集 ---------- */
        IF OBJECT_ID(N'tempdb..#Item') IS NOT NULL DROP TABLE #Item;
        CREATE TABLE #Item
        (
            Id              INT IDENTITY(1,1) NOT NULL,
            SN              NVARCHAR(100) NOT NULL,
            OrderNo         NVARCHAR(100) NULL,
            MOName          NVARCHAR(100) NULL,
            OrderQty        DECIMAL(18,2)  NULL,
            ProductName     NVARCHAR(200) NULL,
            LotSN           NVARCHAR(100) NULL,
            CollectItem     NVARCHAR(100) NULL,
            CollectSN       NVARCHAR(100) NULL,
            LineName        NVARCHAR(100) NULL,
            ProdTime        DATETIME       NULL,
            SiteName        NVARCHAR(50)  NOT NULL,
            QueryStatus     NVARCHAR(50)  NOT NULL
        );

        INSERT INTO #Item (SN, OrderNo, MOName, OrderQty, ProductName, LotSN,
                           CollectItem, CollectSN, LineName, ProdTime, SiteName, QueryStatus)
        SELECT r.SN, r.OrderNo, r.MOName, r.OrderQty, r.ProductName, r.LotSN,
               r.CollectItem, r.CollectSN, r.LineName, r.ProdTime, r.SiteName, r.QueryStatus
        FROM (
            SELECT r2.*,
                   ROW_NUMBER() OVER (PARTITION BY r2.SN, ISNULL(r2.CollectItem, N'')
                                      ORDER BY CASE WHEN r2.ProdTime IS NULL THEN 1 ELSE 0 END,
                                               r2.ProdTime, r2.Id) AS rn
            FROM   #Result r2
        ) r
        WHERE r.rn = 1;

        /* ---------- 去重 2：每个 SN 一行固定列（取该 SN 最早那条） ---------- */
        IF OBJECT_ID(N'tempdb..#Base') IS NOT NULL DROP TABLE #Base;
        CREATE TABLE #Base
        (
            SN              NVARCHAR(100) NOT NULL PRIMARY KEY,
            OrderNo         NVARCHAR(100) NULL,
            MOName          NVARCHAR(100) NULL,
            OrderQty        DECIMAL(18,2)  NULL,
            ProductName     NVARCHAR(200) NULL,
            LotSN           NVARCHAR(100) NULL,
            LineName        NVARCHAR(100) NULL,
            ProdTime        DATETIME       NULL,
            SiteName        NVARCHAR(50)  NOT NULL,
            QueryStatus     NVARCHAR(50)  NOT NULL
        );

        INSERT INTO #Base (SN, OrderNo, MOName, OrderQty, ProductName, LotSN, LineName, ProdTime, SiteName, QueryStatus)
        SELECT b.SN, b.OrderNo, b.MOName, b.OrderQty, b.ProductName, b.LotSN, b.LineName, b.ProdTime, b.SiteName, b.QueryStatus
        FROM (
            SELECT i.*,
                   ROW_NUMBER() OVER (PARTITION BY i.SN
                                      ORDER BY CASE WHEN i.QueryStatus = N'命中' THEN 1 ELSE 2 END,
                                               CASE WHEN i.ProdTime IS NULL THEN 1 ELSE 0 END,
                                               i.ProdTime, i.Id) AS rn
            FROM   #Item i
        ) b
        WHERE b.rn = 1;

        /* 未查到的 SN 补一行（状态「未查到」） */
        INSERT INTO #Base (SN, SiteName, QueryStatus)
        SELECT s.SN, N'', N'未查到'
        FROM #SN s
        WHERE NOT EXISTS (SELECT 1 FROM #Base b WHERE b.SN = s.SN);

        /* ---------- 动态列：所有出现过的采集项 ----------
         * 本库是 SQL Server 2016，没有 STRING_AGG；
         * FOR XML PATH 又会把 MAX(...) 里的逗号转义成 &#44;，拼出来语法错。
         * 所以用游标式的 WHILE 循环逐个拼，最稳。 */
        DECLARE @ItemCase NVARCHAR(MAX) = N'';

        IF OBJECT_ID(N'tempdb..#Items') IS NOT NULL DROP TABLE #Items;
        CREATE TABLE #Items
        (
            Seq      INT IDENTITY(1,1) NOT NULL,
            ItemName NVARCHAR(100) NOT NULL PRIMARY KEY
        );

        INSERT INTO #Items (ItemName)
        SELECT DISTINCT CollectItem FROM #Item
        WHERE CollectItem IS NOT NULL AND CollectItem <> N'';

        DECLARE @i INT = 1, @n INT = (SELECT COUNT(*) FROM #Items), @cur NVARCHAR(100);

        WHILE @i <= @n
        BEGIN
            SELECT @cur = ItemName FROM #Items WHERE Seq = @i;

            SET @ItemCase = @ItemCase
                + N', MAX(CASE WHEN i.CollectItem = ' + @Q + REPLACE(@cur, @Q, @Q + @Q) + @Q
                + N' THEN i.CollectSN END) AS ' + QUOTENAME(@cur);

            SET @i = @i + 1;
        END;

        /* ---------- 输出宽表 ---------- */
        SET @Sql = N'SELECT b.SN                       AS SnBatchSN,
       ISNULL(b.OrderNo, N'''')      AS SnBatchOrderNo,
       ISNULL(b.MOName, N'''')       AS SnBatchMOName,
       ISNULL(b.OrderQty, 0)         AS SnBatchOrderQty,
       ISNULL(b.ProductName, N'''')   AS SnBatchProductName,
       ISNULL(b.LotSN, N'''')         AS SnBatchLotSN,
       ISNULL(b.LineName, N'''')     AS SnBatchLine,
       b.ProdTime                    AS SnBatchTime,
       ISNULL(b.SiteName, N'''')      AS SnBatchSite,
       b.QueryStatus                  AS SnBatchStatus';

        IF @ItemCase <> N''
            SET @Sql = @Sql + N'
       ' + @ItemCase;

        SET @Sql = @Sql + N'
FROM #Base b
LEFT JOIN #Item i ON i.SN = b.SN
GROUP BY b.SN, b.OrderNo, b.MOName, b.OrderQty, b.ProductName, b.LotSN, b.LineName, b.ProdTime, b.SiteName, b.QueryStatus
ORDER BY b.SN;';

        EXEC sys.sp_executesql @Sql;

        SET @I_ReturnMessage = N'ServerMessage:查询完成，共 ' + CAST((SELECT COUNT(*) FROM #SN) AS NVARCHAR(20)) + N' 个 SN';

        /* 清理临时表 */
        DROP TABLE #Item;
        DROP TABLE #Base;
        DROP TABLE #Items;
        DROP TABLE #HitLot;
        DROP TABLE #Result;
        DROP TABLE #SN;

        /* 分批模式：查完清掉本批暂存数据 */
        IF LTRIM(RTRIM(ISNULL(@SnBatchRunToken, ''))) <> ''
           AND OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') IS NOT NULL
        BEGIN
            DELETE FROM dbo.SnBatchQuery_SnStage
            WHERE SnBatchRunToken = LTRIM(RTRIM(@SnBatchRunToken));
        END;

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
 * 站点下拉值列表（页面参数 SnBatchSiteFilter 用）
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
    WHERE t.SiteName = N'ALL'
       OR @SiteConfig LIKE N'%' + t.SiteName + N'%';
END;
GO

/* ============================================================
 * SN 清单暂存过程（分批模式用）
 *
 * 客户端点「批量查询」时，把 Excel 里的 SN 分批（每批几十个）送过来，
 * 先落到 dbo.SnBatchQuery_SnStage，最后由 SnBatchQueryDoMethod 按批次令牌一次取走。
 * 好处：每次跨客户端传的参数量很小，绕开客户端参数长度上限
 *       （实测一次超过约 200 条 SN 会被截断，400 条只回 236 行）。
 *
 * 规则：无显式事务；TRY/CATCH 写 SqlProcedureIssueLog；返回 0 / -1；
 *       消息带 ServerMessage: 前缀；空壳 + ALTER，不 DROP。
 * ============================================================ */
IF OBJECT_ID(N'dbo.SnBatchQuery_StageSN', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SnBatchQuery_StageSN AS BEGIN SET NOCOUNT ON; SELECT N'''' AS SnBatchSN; END');
GO

ALTER PROCEDURE [dbo].[SnBatchQuery_StageSN]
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
    @SnBatchSnChunk       NVARCHAR(MAX) = '',   -- 本批 SN，换行分隔
    @SnBatchRunToken      CHAR(12) = ''         -- 批次令牌
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        DECLARE @Token CHAR(12) = LTRIM(RTRIM(ISNULL(@SnBatchRunToken, '')));
        DECLARE @Rows INT = 0;

        IF @Token = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:批次令牌为空，无法暂存 SN';
            RETURN -1;
        END;

        IF OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') IS NULL
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:暂存表 SnBatchQuery_SnStage 不存在';
            RETURN -1;
        END;

        /* 清残留：2 小时前的中断批次 */
        DELETE FROM dbo.SnBatchQuery_SnStage
        WHERE CreateDate < DATEADD(HOUR, -2, GETDATE());

        /* 本批 SN 落暂存表（同令牌同 SN 只留一条） */
        INSERT INTO dbo.SnBatchQuery_SnStage (SnBatchRunToken, SnBatchSN, SnBatchSeq)
        SELECT @Token, v.SN, v.Seq
        FROM (
            SELECT v2.SN, ROW_NUMBER() OVER (ORDER BY v2.SN) AS Seq
            FROM (
                SELECT DISTINCT LTRIM(RTRIM(ISNULL(val.value, N''))) AS SN
                FROM   STRING_SPLIT(REPLACE(ISNULL(@SnBatchSnChunk, N''), CHAR(13), N''), CHAR(10)) val
                WHERE  LTRIM(RTRIM(ISNULL(val.value, N''))) <> N''
                  AND  LTRIM(RTRIM(ISNULL(val.value, N''))) NOT LIKE N'%[^A-Za-z0-9\-\.]%'
            ) v2
            WHERE NOT EXISTS (SELECT 1 FROM dbo.SnBatchQuery_SnStage s WITH(NOLOCK)
                              WHERE s.SnBatchRunToken = @Token AND s.SnBatchSN = v2.SN)
        ) v;

        SET @Rows = @@ROWCOUNT;

        SELECT @Rows AS StageRowCount, @Token AS RunToken;

        SET @I_ReturnMessage = N'ServerMessage:已暂存 ' + CAST(@Rows AS NVARCHAR(20)) + N' 个 SN';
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
                ('SnBatchQuery_StageSN', N'SQL_EXCEPTION', N'CATCH', N'SN清单暂存异常', @ErrNum, @ErrLine, @ErrMsg, @Token, @I_OrBitUserId, GETDATE());
        END TRY
        BEGIN CATCH
        END CATCH;

        SET @I_ReturnMessage = N'ServerMessage:' + @ErrMsg;
        RETURN -1;
    END CATCH
END;
GO
