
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

    IF NOT EXISTS (SELECT 1 FROM @SN) RETURN;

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

    /* 段1：按 BaseSN 分组取最早一条 → 唯一批号（远端本地完成，只回传每 SN 一行） */
    SET @Sql = N'
SELECT x.BaseSN AS InputSN,
       SUBSTRING(MIN(x.PickKey), 24, 12) AS LotId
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
GROUP BY x.BaseSN;';

    /* 段1 的结果直接进表变量，不用临时表：
     * 临时表在链接服务器 RPC 里会触发分布式事务提升（7391），表变量不会。 */
    DECLARE @HitLot TABLE (InputSN NVARCHAR(100) NOT NULL, LotId CHAR(12) NOT NULL);

    INSERT INTO @HitLot (InputSN, LotId)
    EXEC sys.sp_executesql @Sql, N'@Item NVARCHAR(100)', @Item = @ItemName;

    IF NOT EXISTS (SELECT 1 FROM @HitLot) RETURN;

    /* 段2：按批号展开该批全部采集项（远端本地 JOIN，不回传中间结果） */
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
