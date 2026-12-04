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
    @SnBatchSiteFilter    NVARCHAR(50) = N'',    -- 旧单选站点（页面已隐藏，保留兼容老调用方）
    @SnBatchRunToken      CHAR(12) = '',         -- 批次令牌：非空时从暂存表取 SN（分批模式）
    /* ---- 站点勾选框（深圳TV / 墨西哥TV / 越南TV）----
     * 客户端把勾选值当字符传进来（'1' / 'true' / 'True'），所以用 NVARCHAR 收，
     * 内部再转 BIT，避免转换报错。
     * 三个都传 NULL = 老调用方（没传这三个）→ 回落旧的 @SnBatchSiteFilter 逻辑。 */
    @SnBatchChkSZ         NVARCHAR(10) = NULL,   -- 勾选：深圳TV
    @SnBatchChkMX         NVARCHAR(10) = NULL,   -- 勾选：墨西哥TV
    @SnBatchChkVN         NVARCHAR(10) = NULL    -- 勾选：越南TV
    /* 注：2026-12-04 曾加过 @SnBatchSessionToken / @SnBatchIsLastBatch 两个参数，
     *     配合物理表 SnBatchQuery_ResultStage 做服务端累积。网格确认是替换语义后，
     *     改成客户端累积（ObjectScript 里 DataTable.Merge），物理表和这两个参数都已撤掉。
     *     本过程现在只负责「查本批、返回本批」，不跨调用保留任何状态。 */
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

        /* ---------- 站点配置 ----------
         * 站点由页面三个勾选框决定（深圳TV / 墨西哥TV / 越南TV）。
         * 勾选值客户端当字符传（'1' / 'true'），内部转 BIT，避免类型转换报错。
         * 总闸 SysParameter '[SN Batch Query Sites]' 仍然管「这个环境允许查哪些站点」，
         * 与勾选框取交集：勾上了但总闸没放行的站点不查（不发跨库 SQL）。 */
        DECLARE @SiteConfig NVARCHAR(400) = N'';

        SELECT @SiteConfig = ISNULL(ParameterValue, N'')
        FROM   dbo.SysParameter WITH(NOLOCK)
        WHERE  ParameterName = N'[SN Batch Query Sites]';

        IF ISNULL(LTRIM(RTRIM(@SiteConfig)), N'') = N''
            SET @SiteConfig = N'深圳';

        /* 勾选值：客户端可能给 '1' / 'true' / 'True'，也可能给 '0' / '' / NULL。
         * 除了明确列出的真假值，其余非空字符串一律当「已勾」，避免客户端编码差异导致漏查。 */
        DECLARE @ChkSZ BIT = CASE WHEN LTRIM(RTRIM(ISNULL(@SnBatchChkSZ, N''))) = N'' THEN 0
                                  WHEN LTRIM(RTRIM(@SnBatchChkSZ)) IN (N'0', N'false', N'False', N'no', N'No', N'n', N'N') THEN 0
                                  ELSE 1 END;
        DECLARE @ChkMX BIT = CASE WHEN LTRIM(RTRIM(ISNULL(@SnBatchChkMX, N''))) = N'' THEN 0
                                  WHEN LTRIM(RTRIM(@SnBatchChkMX)) IN (N'0', N'false', N'False', N'no', N'No', N'n', N'N') THEN 0
                                  ELSE 1 END;
        DECLARE @ChkVN BIT = CASE WHEN LTRIM(RTRIM(ISNULL(@SnBatchChkVN, N''))) = N'' THEN 0
                                  WHEN LTRIM(RTRIM(@SnBatchChkVN)) IN (N'0', N'false', N'False', N'no', N'No', N'n', N'N') THEN 0
                                  ELSE 1 END;

        /* 是不是新页面（三个勾选框）发起的查询：
         * 新页面查询一定带批次令牌（客户端每次生成一个 GUID）；
         * 老调用方（直接调过程、旧版一次性传参）没有令牌 → 走旧口径。 */
        DECLARE @ChkProvided BIT = CASE WHEN LTRIM(RTRIM(ISNULL(@SnBatchRunToken, ''))) <> '' THEN 1 ELSE 0 END;

        /* 传了勾选但一个都没勾 → 不查，直接回空并提示 */
        IF @ChkProvided = 1 AND @ChkSZ = 0 AND @ChkMX = 0 AND @ChkVN = 0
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
            SET @I_ReturnMessage = N'ServerMessage:请至少勾选一个查询站点（深圳TV / 墨西哥TV / 越南TV）';
            RETURN 0;
        END;

        DECLARE @Sites TABLE
        (
            Seq        INT IDENTITY(1,1) NOT NULL,
            SiteName   NVARCHAR(50)  NOT NULL,
            Prefix     NVARCHAR(200) NOT NULL,
            ItemName   NVARCHAR(100) NOT NULL,   -- 该站点的目标采集项
            LinkServer NVARCHAR(100) NULL,       -- NULL = 本地库；否则为链接服务器名
            Enabled    BIT            NOT NULL
        );

        /* 站点开关：页面勾选框为准（勾了就查）。
         * 老调用方（没传这三个参数）→ 回落 SysParameter '[SN Batch Query Sites]' 里的站点。
         * 链接服务器是否存在的第二道保险见下面（不在 sys.servers 里就跳过该站点）。
         *
         * ⚠️ 插入顺序 = 查询顺序，**深圳 → 墨西哥 → 越南**（2026-12-04 用户指定）。
         * 配合「首次命中即止」：每跑完一个站就把已命中的 SN 从待查清单剔掉，
         * 下一站只查剩下的。深圳是本地库最快，先跑它能最大程度减少跨库工作量。 */
        /* Enabled = 总闸放行 AND（老调用方：默认查；新页面：勾选框）
         * 2026-12-04 改成取交集：原来新页面只看勾选框、总闸完全不生效，和上面注释写的不一致，
         * 测试库（总闸「深圳」）勾了墨西哥也会真发跨库 SQL —— 测试库那条墨西哥链路登录是坏的，
         * 会把整批刷成「查询失败」。取交集后：总闸没放行的站点一律不发跨库 SQL。 */
        INSERT INTO @Sites (SiteName, Prefix, ItemName, LinkServer, Enabled)
        VALUES (N'深圳',   N'dbo.',                         N'解码板',                   NULL,          CASE WHEN @SiteConfig LIKE N'%深圳%'   THEN (CASE WHEN @ChkProvided = 1 THEN @ChkSZ ELSE 1 END) ELSE 0 END),
               (N'墨西哥', N'[10.250.9.38].TV.dbo.',         N'解码板',                   N'10.250.9.38', CASE WHEN @SiteConfig LIKE N'%墨西哥%' THEN (CASE WHEN @ChkProvided = 1 THEN @ChkMX ELSE 1 END) ELSE 0 END),
               (N'越南',   N'[10.254.2.39].OrBitXIZC.dbo.', N'一体板（解码板与电源板）', N'10.254.2.39', CASE WHEN @SiteConfig LIKE N'%越南%'   THEN (CASE WHEN @ChkProvided = 1 THEN @ChkVN ELSE 1 END) ELSE 0 END);

        /* ---------- 批次参数 ---------- */
        DECLARE @Q        NVARCHAR(10)  = N'''';
        DECLARE @SNInList NVARCHAR(MAX) = N'';
        DECLARE @LikeOr   NVARCHAR(MAX) = N'';
        DECLARE @Sql      NVARCHAR(MAX) = N'';
        DECLARE @Prefix   NVARCHAR(200) = N'';
        DECLARE @Item     NVARCHAR(100) = N'';
        DECLARE @SiteLabel NVARCHAR(50) = N'';
        DECLARE @SiteFailed BIT = 0;
        DECLARE @SNText   NVARCHAR(MAX) = N'';   -- 本批 SN，换行分隔（给远端过程用）
        DECLARE @TranCount INT = 0;              -- 调远端过程前记一下事务数，失败时好定位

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

        /* ---------- 待查清单（首次命中即止，2026-12-04）----------
         * #Pending：本批还没命中的 SN。每跑完一个站就把命中的剔掉，下一站只查剩下的。
         * #FailedSN：本批有站点查询失败的 SN（最后判定「查询失败」而不是「未查到」）。 */
        IF OBJECT_ID(N'tempdb..#Pending') IS NOT NULL DROP TABLE #Pending;
        CREATE TABLE #Pending (SN NVARCHAR(100) NOT NULL PRIMARY KEY);

        IF OBJECT_ID(N'tempdb..#FailedSN') IS NOT NULL DROP TABLE #FailedSN;
        CREATE TABLE #FailedSN (SN NVARCHAR(100) NOT NULL PRIMARY KEY);

        /* ---------- 第 1 段 B 的候选行暂存（2026-12-04 优化）----------
         * 原写法把 ROW_NUMBER() 直接开在 P0 表 DataChainAssembly 上（违反 sql-query-safety
         * 「禁止在 P0 表上排序/开窗」）。一条 SN 的前缀命中量深圳实测 32414 行，
         * 一批 200 条时排序工作区可能上百万行，有 tempdb 溢出风险。
         * 改成：候选行原样落 #Seed（只走索引 seek），再在临时表上开窗取最早一条。 */
        IF OBJECT_ID(N'tempdb..#Seed') IS NOT NULL DROP TABLE #Seed;
        CREATE TABLE #Seed
        (
            Id           INT IDENTITY(1,1) NOT NULL,
            BaseSN       NVARCHAR(50)  NULL,
            LotId        CHAR(12)      NULL,
            AssemblyTime DATETIME      NULL,
            SeedId       CHAR(12)      NULL
        );

        WHILE @BatchFrom <= (SELECT ISNULL(MAX(RowNo), 0) FROM #SN)
        BEGIN
            SET @BatchNo = @BatchNo + 1;
            SET @BatchTo = @BatchFrom + @BatchSize - 1;

            /* 本批全部 SN 进待查清单 */
            DELETE FROM #Pending;
            DELETE FROM #FailedSN;
            INSERT INTO #Pending (SN)
            SELECT s.SN FROM #SN s WHERE s.RowNo BETWEEN @BatchFrom AND @BatchTo;

            SET @Seq = 1;

            WHILE @Seq <= (SELECT ISNULL(MAX(Seq), 0) FROM @Sites)
            BEGIN
                /* 逐站点取配置：先清空再赋值，避免上一轮的值残留 */
                SET @SiteLabel = N'';
                SET @Prefix    = N'';
                SET @Item      = N'';

                SELECT @SiteLabel = SiteName, @Prefix = Prefix, @Item = ItemName
                FROM   @Sites WHERE Seq = @Seq;

                /* 前面站点已全部命中 → 本批不用再查了，直接收工 */
                IF NOT EXISTS (SELECT 1 FROM #Pending)
                BEGIN
                    SET @Seq = @Seq + 1;
                    CONTINUE;
                END;

                /* 站点没勾 / 链接服务器在本库不存在 → 直接跳过。
                 * 2026-12-04 优化：这两道判断必须放在下面三段字符串拼接之前，
                 * 否则没勾的站点每批也要白拼一遍 @SNInList / @LikeOr / @SNText。 */
                IF (SELECT Enabled FROM @Sites WHERE Seq = @Seq) = 0
                   OR ((SELECT LinkServer FROM @Sites WHERE Seq = @Seq) IS NOT NULL
                       AND NOT EXISTS (SELECT 1 FROM sys.servers WHERE name = (SELECT LinkServer FROM @Sites WHERE Seq = @Seq)))
                BEGIN
                    SET @Seq = @Seq + 1;
                    CONTINUE;
                END;

                /* ---------- 本批剩余 SN 的内联清单（每站按 #Pending 重建）---------- */
                SELECT @SNInList =
                    ISNULL((
                        SELECT STUFF((SELECT N', ' + @Q + p.SN + @Q
                                      FROM #Pending p ORDER BY p.SN
                                      FOR XML PATH('')), 1, 2, N'')
                    ), N'');

                /* 前缀 OR 列表：拼给动态 SQL 用，别名必须写成 seed（动态 SQL 里的表别名） */
                SELECT @LikeOr =
                    ISNULL((
                        SELECT STUFF((SELECT N' OR seed.CollectSN LIKE ' + @Q + p.SN + N'/%' + @Q
                                      FROM #Pending p ORDER BY p.SN
                                      FOR XML PATH('')), 1, 4, N'')
                    ), N'');

                /* 换行分隔的本批 SN：远端过程 SnBatchQuery_Remote 收这个格式。
                 * ⚠️ 必须用 FOR XML PATH(''), TYPE).value(...) 取值：
                 *    直接 FOR XML PATH('') 会把换行编码成 &#x0D; &#x0A; 实体，
                 *    拼进 OPENQUERY 字符串后远端按 CHAR(10) 切不开，SN 全被字符集过滤掉
                 *    （实测墨西哥报 7357）。用 TYPE + .value() 才是解码后的原文。 */
                SELECT @SNText =
                    ISNULL((
                        SELECT STUFF((
                            SELECT NCHAR(13) + NCHAR(10) + p.SN
                            FROM #Pending p ORDER BY p.SN
                            FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N'')
                    ), N'');

                /* 站点已启用、链接服务器在位：开查（两道判断已提前） */
                BEGIN
                    SET @SiteFailed = 0;

                    BEGIN TRY
                        IF (SELECT LinkServer FROM @Sites WHERE Seq = @Seq) IS NOT NULL
                        BEGIN
                            /* ============================================================
                             * 远端站点（越南 / 墨西哥）：OPENQUERY 包远端存储过程
                             *
                             * 为什么不走四部分名下推查询：
                             *   ROW_NUMBER() OVER (PARTITION BY ...) 无法下推到远端，
                             *   SQL Server 会把远端整批匹配行拉回本地再排序。
                             *   实测越南 1 条 SN 就要 4.15 秒，100 条 × 2 站 × 2 批 ≈ 800 秒
                             *   → 客户端卡死。
                             *
                             * 为什么用 OPENQUERY 而不是 INSERT...EXEC：
                             *   实测 INSERT INTO #t ... EXEC [远端].过程 → 两地都报 7391
                             *   （INSERT...EXEC 要为 INSERT 开事务，目标又是远端过程，
                             *     SQL Server 提升成分布式事务，而深圳↔越南/墨西哥 MSDTC 不通）。
                             *   换成 INSERT ... SELECT * FROM OPENQUERY(链路, 'EXEC ...过程...')
                             *   就不开事务了，两地实测都通：越南 0.47 秒 / 墨西哥 1.93 秒。
                             *
                             * ⚠️ OPENQUERY 的第二个参数是字符串，不能传变量，
                             *    所以 SN 清单和采集项名要拼进字符串里（值里单引号要转义）。
                             * ============================================================ */
                            SET @TranCount = @@TRANCOUNT;

                            DECLARE @RemoteDb NVARCHAR(100) =
                                CASE @SiteLabel
                                    WHEN N'越南'   THEN N'OrBitXIZC'
                                    WHEN N'墨西哥' THEN N'TV'
                                    ELSE N''
                                END;
                            DECLARE @LinkName NVARCHAR(100) =
                                (SELECT LinkServer FROM @Sites WHERE Seq = @Seq);

                            IF @RemoteDb = N''
                                RAISERROR(N'未知远端站点：%s', 16, 1, @SiteLabel);

                            /* 远端过程调用串。SN 清单已过滤成 [A-Za-z0-9\-\.]，不含引号；
                             * 采集项名里的单引号要转义成两个。
                             * ⚠️ 换行统一成 CHAR(10)：OPENQUERY 的字符串经过 OLE DB 传输，
                             *    CR LF 会被吃掉或变形，远端按 CHAR(10) 切分就对不上
                             *    （实测墨西哥报 7357）。这里先在本地把 CR 去掉。 */
                            DECLARE @RemoteCall NVARCHAR(MAX) =
                                N'EXEC ' + @RemoteDb + N'.dbo.SnBatchQuery_Remote'
                              + N' @SnBatchSnList=N''' + REPLACE(REPLACE(@SNText, NCHAR(13), N''), N'''', N'''''') + N''','
                              + N' @ItemName=N''' + REPLACE(@Item, N'''', N'''''') + N''','
                              + N' @SiteLabel=N''' + REPLACE(@SiteLabel, N'''', N'''''') + N''','
                              + N' @BatchNo=' + CAST(@BatchNo AS NVARCHAR(10));

                            SET @Sql = N'INSERT INTO #Result (SN, LotId, OrderNo, MOName, OrderQty, ProductName, LotSN,
       CollectItem, CollectSN, LineName, ProdTime, SiteName, QueryStatus)
SELECT * FROM OPENQUERY(' + QUOTENAME(@LinkName) + N', '
     + N'''' + REPLACE(@RemoteCall, N'''', N'''''') + N'''' + N');';

                            EXEC sys.sp_executesql @Sql;
                        END
                        ELSE
                        BEGIN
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
                         * 后面的批号展开会直接超时。
                         * 2026-12-04 优化：开窗挪到临时表 #Seed 上做，不在 P0 表上排序。 */
                        SET @Sql = N'INSERT INTO #Seed (BaseSN, LotId, AssemblyTime, SeedId)
SELECT CASE WHEN CHARINDEX(''/'', seed.CollectSN) > 0
            THEN LEFT(seed.CollectSN, CHARINDEX(''/'', seed.CollectSN) - 1)
            ELSE seed.CollectSN END,
       seed.LotId, seed.AssemblyTime, seed.DataChainAssemblyId
FROM ' + @Prefix + N'DataChainAssembly seed WITH(NOLOCK)
WHERE seed.IsCancel = 0 AND seed.LotId IS NOT NULL AND seed.ItemName = @Item
  AND (seed.CollectSN IN (' + @SNInList + N')';

                        IF @LikeOr <> N''
                            SET @Sql = @Sql + N' OR (' + @LikeOr + N')';

                        SET @Sql = @Sql + N');';

                        DELETE FROM #Seed;
                        EXEC sys.sp_executesql @Sql, N'@Item NVARCHAR(100)', @Item = @Item;

                        /* 临时表上开窗：每个输入 SN 只留最早一条 → 唯一批号 */
                        INSERT INTO #HitLot (SiteName, BatchNo, InputSN, LotId)
                        SELECT @SiteLabel, @BatchNo, x.BaseSN, x.LotId
                        FROM (
                            SELECT s.BaseSN, s.LotId,
                                   ROW_NUMBER() OVER (
                                       PARTITION BY s.BaseSN
                                       ORDER BY CASE WHEN s.AssemblyTime IS NULL THEN 1 ELSE 0 END,
                                                s.AssemblyTime, s.SeedId) AS rn
                            FROM #Seed s
                        ) x
                        WHERE x.rn = 1;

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
/* 订单数量：按本批订单号走 IX_OrderFieldSetting_SOName，不再每批整表 GROUP BY（2026-12-04 优化） */
OUTER APPLY (SELECT MAX(ofs.Quantity) AS Quantity FROM ' + @Prefix + N'OrderFieldSetting ofs WITH(NOLOCK)
             WHERE ofs.SOName = m.SOName) ofs
WHERE h.SiteName = @SiteLabel AND h.BatchNo = @BatchNo;';

                        EXEC sys.sp_executesql @Sql, N'@SiteLabel NVARCHAR(50), @BatchNo INT',
                                               @SiteLabel = @SiteLabel, @BatchNo = @BatchNo;
                        END;  /* 本地站点分支结束 */
                END TRY
                BEGIN CATCH
                    SET @SiteFailed = 1;

                    BEGIN TRY
                        INSERT INTO dbo.SqlProcedureIssueLog
                            (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, ParamBrief, OrBitUserId, CreateDate)
                        VALUES
                            ('SnBatchQueryDoMethod', N'SQL_EXCEPTION', N'SITE_QUERY', N'站点查询失败：' + @SiteLabel,
                             ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(),
                             @SiteLabel + N' TranCount=' + CAST(@TranCount AS NVARCHAR(10)),
                             @I_OrBitUserId, GETDATE());
                    END TRY
                    BEGIN CATCH
                    END CATCH;
                END CATCH;

                /* 首次命中即止：本站在本批命中的 SN 从待查清单剔掉，下一站不再查。
                 * #Result.SN 就是输入 SN（本地第 2 段用 h.InputSN，远端过程用 InputSN）。 */
                DELETE p
                FROM #Pending p
                WHERE EXISTS (SELECT 1 FROM #Result r
                              WHERE r.SN = p.SN AND r.SiteName = @SiteLabel);

                /* 该站点本批整体失败：把当时还在待查的 SN 记进 #FailedSN。
                 * 不直接写「查询失败」行 —— 后面站点可能命中，最终判定放到站点循环之后。 */
                IF @SiteFailed = 1
                    INSERT INTO #FailedSN (SN)
                    SELECT p.SN FROM #Pending p
                    WHERE NOT EXISTS (SELECT 1 FROM #FailedSN f WHERE f.SN = p.SN);
                END;

                SET @Seq = @Seq + 1;
            END;

            /* 三个站都跑完了，还没命中的 SN 出结果行：
             * 有站点失败过 → 「查询失败」（其实不知道）；全跑完都没命中 → 「未查到」。
             * 首次命中即止下，这里只会出现「确实哪儿都没有」的 SN。 */
            INSERT INTO #Result (SN, LotId, SiteName, QueryStatus)
            SELECT p.SN, N'', N'',
                   CASE WHEN EXISTS (SELECT 1 FROM #FailedSN f WHERE f.SN = p.SN)
                        THEN N'查询失败' ELSE N'未查到' END
            FROM #Pending p;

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
        WHERE b.rn = 1
          /* 兜底：历史日志里出现过 2627（#Base 主键重复）。现行 rn = 1 逻辑结构上不会产生，
           * 这里再加一道 NOT EXISTS，保证无论如何都不炸整批（2026-12-04） */
          AND NOT EXISTS (SELECT 1 FROM #Base x WHERE x.SN = b.SN);

        /* 「未查到 / 查询失败」补行已经在站点循环之后做完了（首次命中即止），
         * 这里不能再按 #SN 补 —— 否则前面站点已命中的 SN 会被再补一条「未查到」。 */

        /* 跨批累积不在这里做：网格刷新是替换语义，客户端每批都要看到累计结果，
         * 所以由 ObjectScript 累积（DataTable.Merge）后自己绑网格。
         * 本过程只负责「查本批、返回本批」，不跨调用保留任何状态。 */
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

        /* 跨批累积在客户端做（ObjectScript DataTable.Merge），这里只管本批。
         * 排序按 SN 字母序；Excel 原行序由客户端按自己累积的顺序保证。 */
        SET @Sql = @Sql + N'
FROM #Base b
LEFT JOIN #Item i ON i.SN = b.SN
GROUP BY b.SN, b.OrderNo, b.MOName, b.OrderQty, b.ProductName, b.LotSN, b.LineName, b.ProdTime, b.SiteName, b.QueryStatus
ORDER BY b.SN;';

        EXEC sys.sp_executesql @Sql;

        SET @I_ReturnMessage = N'ServerMessage:本批完成，本批 ' + CAST((SELECT COUNT(*) FROM #SN) AS NVARCHAR(20)) + N' 个 SN';

        /* 清理临时表 */
        DROP TABLE #Seed;
        DROP TABLE #Item;
        DROP TABLE #Base;
        DROP TABLE #Items;
        DROP TABLE #HitLot;
        DROP TABLE #Result;
        DROP TABLE #SN;

        /* 分批模式：查完清掉本批暂存数据 */
        DECLARE @RunTok CHAR(12) = LTRIM(RTRIM(ISNULL(@SnBatchRunToken, '')));
        IF @RunTok <> ''
           AND OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') IS NOT NULL
        BEGIN
            DELETE FROM dbo.SnBatchQuery_SnStage
            WHERE SnBatchRunToken = @RunTok;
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
                ('SnBatchQueryDoMethod', N'SQL_EXCEPTION', N'CATCH', N'SN批量查询异常', @ErrNum, @ErrLine, @ErrMsg,
                 N'SZ=' + ISNULL(@SnBatchChkSZ, N'') + N',MX=' + ISNULL(@SnBatchChkMX, N'') + N',VN=' + ISNULL(@SnBatchChkVN, N'') + N',Filter=' + ISNULL(@SnBatchSiteFilter, N''),
                 @I_OrBitUserId, GETDATE());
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
