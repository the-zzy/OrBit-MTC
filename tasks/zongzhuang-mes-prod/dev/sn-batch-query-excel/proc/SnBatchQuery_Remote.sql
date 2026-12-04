-- ============================================================
-- 远端 SN 查询过程（同一份脚本部署到越南TV / 墨西哥TV）
--
-- 目的：把「链接服务器下推查询」改成「调用远端存储过程」。
--   下推的问题：ROW_NUMBER() OVER (PARTITION BY ...) 无法下推，
--   SQL Server 会把远端整批匹配行拉回本地再排序（实测越南 1 条 SN 就要 4.15 秒，
--   100 条 × 2 站 × 2 批 ≈ 800 秒 → 客户端卡死）。
--   放进远端过程：索引和优化器都在远端本地，只回传聚合后的少量结果。
--
-- 采集项名按站点不同：
--   越南 OrBitXIZC = 一体板（解码板与电源板）
--   墨西哥 TV      = 解码板
--   → 用 @ItemName 参数传入，不写死。
--
-- ⚠️ 唯一出口（2026-12-04 修复 7357）：
--   过程**必须**返回一条结果集，空输入 / 零命中也要返回（零行）。
--   原来有 `IF NOT EXISTS (...) RETURN;` 提前返回，深圳侧
--   `OPENQUERY(链路, 'EXEC ...过程...')` 在远端一条结果集都没有时
--   OLE DB 探测不到列 → 报 7357「object has no columns」。
--   实测：墨西哥 10 次、越南 1 次 7357 全部出现在零命中批次。
--   现在所有路径都汇到文件末尾那一个 SELECT。
--
-- 只读过程：只 SELECT，不改任何数据。
-- 账号要求：远端库上要能 CREATE PROCEDURE（越南/墨西哥当前账号是 dbo + db_owner，可以）。
-- ============================================================
IF OBJECT_ID(N'dbo.SnBatchQuery_Remote', N'P') IS NOT NULL
    DROP PROCEDURE dbo.SnBatchQuery_Remote;
GO

CREATE PROCEDURE dbo.SnBatchQuery_Remote
    @SnBatchSnList  NVARCHAR(MAX) = '',   -- 待查 SN，换行分隔
    @ItemName        NVARCHAR(100) = N'解码板',  -- 该站点的目标采集项名
    @SiteLabel       NVARCHAR(50)  = N'',  -- 回填用的站点标签
    @BatchNo         INT = 1
AS
BEGIN
    SET NOCOUNT ON;

    /* ⚠️ 过程内一律用表变量、**不要建临时表**：
     * 临时表在链接服务器 RPC 执行时会触发分布式事务提升，
     * 越南链路（10.254.2.39）不支持 → 报 7391「unable to begin a distributed transaction」。
     * 墨西哥链路能过，但统一按表变量写，两边行为一致。 */
    DECLARE @SN TABLE (RowNo INT IDENTITY(1,1) NOT NULL, SN NVARCHAR(100) NOT NULL PRIMARY KEY);

    INSERT INTO @SN (SN)
    SELECT DISTINCT LTRIM(RTRIM(ISNULL(v.value, N'')))
    FROM STRING_SPLIT(REPLACE(ISNULL(@SnBatchSnList, N''), CHAR(13), N''), CHAR(10)) v
    WHERE LTRIM(RTRIM(ISNULL(v.value, N''))) <> N''
      AND LTRIM(RTRIM(ISNULL(v.value, N''))) NOT LIKE N'%[^A-Za-z0-9\-\.]%';

    /* 命中批号表。空输入 / 零命中时保持空表，最后的 SELECT 返回零行。 */
    DECLARE @HitLot TABLE (InputSN NVARCHAR(100) NOT NULL, LotId CHAR(12) NOT NULL);

    /* 有待查 SN 才拼动态 SQL：空清单会拼出 `IN ()` 语法错。
     * 没有待查 SN 时直接跳过，@HitLot 留空，仍然往下走到唯一的出口 SELECT。 */
    IF EXISTS (SELECT 1 FROM @SN)
    BEGIN
        /* 拼 IN 列表 + 前缀 LIKE 列表（动态 SQL 才能让远端走 IX_DataChainAssembly_CollectSN seek） */
        DECLARE @Q NCHAR(1) = N'''';
        DECLARE @InList  NVARCHAR(MAX) = N'';
        DECLARE @LikeOr  NVARCHAR(MAX) = N'';
        DECLARE @Sql     NVARCHAR(MAX) = N'';

        SELECT @InList = ISNULL((
            SELECT STUFF((SELECT N', ' + @Q + s.SN + @Q
                          FROM @SN s ORDER BY s.SN
                          FOR XML PATH('')), 1, 2, N'')), N'');

        SELECT @LikeOr = ISNULL((
            SELECT STUFF((SELECT N' OR seed.CollectSN LIKE ' + @Q + s.SN + N'/%' + @Q
                          FROM @SN s ORDER BY s.SN
                          FOR XML PATH('')), 1, 4, N'')), N'');

        /* 段1：两条通道合成**一条**动态 SQL（2026-12-04）。
         *   通道 A 整机批号：Lot.LotSN = SN AND LotStatus = '1'
         *     （原版没有这条 → 整机批号在深圳查得到、在越南/墨西哥查不到，表现为「勾了也未查到」）
         *   通道 B 采集项 SN：DataChainAssembly.CollectSN = SN 或 LIKE 'SN/%'，按前缀分组取最早一条
         * ⚠️ 只能有一条 `EXEC sys.sp_executesql`：两条动态 SQL 时，深圳侧 OPENQUERY 探测结果集元数据会报
         *    11514「无法确定元数据，因为过程…中的语句包含动态 SQL」（2026-12-04 实测）。
         * 同一个 SN 两条通道都命中时，PickKey 前缀 '0' < '1'，取通道 A 的批号 → 一个 SN 只锁一个批号。 */
        SET @Sql = N'
SELECT u.InputSN, SUBSTRING(MIN(u.PickKey), 2, 12) AS LotId
FROM (
    SELECT l.LotSN AS InputSN, N''0'' + l.LotId AS PickKey
    FROM dbo.Lot l WITH(NOLOCK)
    WHERE l.LotStatus = ''1'' AND l.LotSN IN (' + @InList + N')
    UNION ALL
    SELECT x.BaseSN, N''1'' + SUBSTRING(MIN(x.PickKey), 24, 12)
    FROM (
        SELECT seed.LotId,
               CASE WHEN CHARINDEX(''/'', seed.CollectSN) > 0
                    THEN LEFT(seed.CollectSN, CHARINDEX(''/'', seed.CollectSN) - 1)
                    ELSE seed.CollectSN END AS BaseSN,
               /* 复合排序键：时间(23字符) + LotId(12字符)，MIN() 取最早一条；
                * AssemblyTime 为 NULL 的排到最后（用最大值代替） */
               CONVERT(CHAR(23),
                       CASE WHEN seed.AssemblyTime IS NULL
                            THEN ''9999-12-31 23:59:59.997''
                            ELSE seed.AssemblyTime END, 126) + seed.LotId AS PickKey
        FROM dbo.DataChainAssembly seed WITH(NOLOCK)
        WHERE seed.IsCancel = 0
          AND seed.LotId IS NOT NULL
          AND seed.ItemName = @Item
          AND (seed.CollectSN IN (' + @InList + N')';

        IF @LikeOr <> N''
            SET @Sql = @Sql + N' OR (' + @LikeOr + N')';

        SET @Sql = @Sql + N')
    ) x
    GROUP BY x.BaseSN
) u
GROUP BY u.InputSN;';

        /* 结果直接进表变量，不用临时表：
         * 临时表在链接服务器 RPC 里会触发分布式事务提升（7391），表变量不会。
         * ⚠️ 必须写成 `INSERT INTO @HitLot ... EXEC`：裸 `EXEC sys.sp_executesql` 会让
         *    OPENQUERY 侧去描述动态 SQL 的结果集，报 11514（2026-12-04 实测两种写法都复现）。 */
        INSERT INTO @HitLot (InputSN, LotId)
        EXEC sys.sp_executesql @Sql, N'@Item NVARCHAR(100)', @Item = @ItemName;
    END;

    /* ============================================================
     * 唯一出口：段2 按批号展开该批全部采集项（远端本地 JOIN，不回传中间结果）。
     * @HitLot 为空时返回同结构的零行 —— 这样 OPENQUERY 永远能拿到列元数据。
     * 不要在这里或上面任何地方提前 RETURN。
     * ============================================================ */
    SELECT h.InputSN,
           l.LotId,
           m.SOName       AS OrderNo,
           m.MOName       AS MOName,
           ofs.Quantity   AS OrderQty,
           pr.ProductName AS ProductName,
           l.LotSN        AS LotSN,
           dca.ItemName   AS CollectItem,
           dca.CollectSN  AS CollectSN,
           wc.WorkcenterName AS LineName,
           dca.AssemblyTime AS ProdTime,
           @SiteLabel     AS SiteName,
           N'命中'         AS QueryStatus
    FROM @HitLot h
    INNER JOIN dbo.Lot l WITH(NOLOCK)
            ON l.LotId = h.LotId AND l.LotStatus = '1'
    INNER JOIN dbo.DataChainAssembly dca WITH(NOLOCK)
            ON dca.LotId = l.LotId AND dca.IsCancel = 0
    LEFT JOIN dbo.MO m WITH(NOLOCK)
           ON m.MOId = dca.MOId
    LEFT JOIN dbo.Workcenter wc WITH(NOLOCK)
           ON wc.WorkcenterId = dca.WorkcenterId
    LEFT JOIN dbo.Product p WITH(NOLOCK)
           ON p.ProductId = dca.ProductId
    LEFT JOIN dbo.ProductRoot pr WITH(NOLOCK)
           ON pr.ProductRootId = p.ProductRootId
    LEFT JOIN (SELECT SOName, MAX(Quantity) AS Quantity
               FROM dbo.OrderFieldSetting WITH(NOLOCK)
               GROUP BY SOName) ofs
           ON ofs.SOName = m.SOName;
END;
GO
