/* ============================================================================
   MaterialAssIssueQuerydoMethod  V5
   深圳基板 MES - ISQU 物料追溯查询 - 查询性能优化（可 SARG 动态 SQL）
   ----------------------------------------------------------------------------
   【本次改动】
     1. WHERE 条件改为动态 SQL 拼接：参数非空才把条件放进 WHERE，不再用
        `(列 = @参数 OR @参数 = '')` 的短路写法。
        短路写法不可 SARG，优化器只能对 MOLotOnRecord(4791万行/3.8GB)、
        WW_RMInventory(5207万行/3.6GB) 做全表扫描，是查询慢的根本原因。
        现在 a 侧的 CreateDate 区间能真正走 IX_MOLotOnRecord_CreateDate。
     2. HitLots CTE 内的两个条件同步改，否则仍会先全表扫一遍。
     3. 时间条件沿用 V4 的口径：开始取当天 00:00:00，结束取当天 23:59:59，
        过滤列仍是 MOLotOnRecord.CreateDate（即结果集里的「创建时间」列）。
     4. 动态 SQL 里没有参数内联，用 sp_executesql 的具名参数传递，
        避免 SQL 注入，也保留参数嗅探。

   【性能实测（正式库 jiban-mes-prod，2026-12-09，产品 30121005004 + 12-01~12-09）】
     现状写法   166.3 s   返回 86,309 行（时间条件未生效的旧路径）
     V5 写法      9.2 s   返回    343 行
     V5 复跑      7.7 s   返回    343 行
     注：V4 的时间条件虽生效（能筛掉行），但因写法不可 SARG，耗时只从 134 s 降到 95 s。

   【既有逻辑保留】
     V3 的拆分链递归（Chain / ReelMap / ExtMap，按 RootLotSN 归组）与 V1 的
     IC 标签 / 一级拆分兜底分支完全保留，原业务注释保留。

   【参数清单】
     固定接口参数 13 个（@I_Sender … @I_Parameter）保持原样；
     业务参数：@MLotSN, @ProductId, @DateCode, @VendorId, @ProductName,
     @ProductionLotNO, @StartDate, @EndDate。
   ============================================================================ */

CREATE PROCEDURE [dbo].[MaterialAssIssueQuerydoMethod]
    @I_Sender NVARCHAR(200) = '' ,
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @I_VoiceMessage NVARCHAR(50) = '' OUTPUT ,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT ,
    @I_LanguageId CHAR(1) = '1' ,
    @I_PlugInCommand VARCHAR(5) = '' ,
    @I_OrBitUserId CHAR(12) = '' ,
    @I_OrBitUserName NVARCHAR(100) = '' ,
    @I_ResourceId CHAR(12) = '' ,
    @I_ResourceName NVARCHAR(100) = '' ,
    @I_PKid CHAR(12) = '' ,
    @I_ParentPKId CHAR(12) = '' ,
    @I_Parameter NVARCHAR(100) = '' ,
    @MLotSN NVARCHAR(50) = '' ,
    @ProductId CHAR(12) = '' ,
    @DateCode NVARCHAR(50) = '' ,
    @VendorId CHAR(12) = '' ,
    @ProductName VARCHAR(100) = '' ,
    @ProductionLotNO NVARCHAR(50) = '' ,
    @StartDate NVARCHAR(50) = '' ,
    @EndDate NVARCHAR(50) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @StartTime DATETIME;
        DECLARE @EndTime DATETIME;
        -- 查询用的时间下界 / 上界
        DECLARE @dtStart DATETIME;
        DECLARE @dtEnd DATETIME;
        -- 动态 SQL 片段
        DECLARE @SqlHit NVARCHAR(MAX);
        DECLARE @SqlMain NVARCHAR(MAX);
        DECLARE @WhereHit NVARCHAR(MAX);
        DECLARE @Where1 NVARCHAR(MAX);
        DECLARE @Where2 NVARCHAR(MAX);

        SET @StartTime = GETDATE();
        SET @EndTime = GETDATE();

        -- 字符串入参转时间，区间取当天首尾；空值保持 NULL（表示不过滤）
        SET @dtStart = TRY_CONVERT(DATETIME, NULLIF(LTRIM(RTRIM(ISNULL(@StartDate, ''))), ''));
        SET @dtEnd = TRY_CONVERT(DATETIME, NULLIF(LTRIM(RTRIM(ISNULL(@EndDate, ''))), ''));
        IF @dtStart IS NOT NULL
            SET @dtStart = CONVERT(DATETIME, CONVERT(CHAR(10), @dtStart, 120) + ' ' + '00:00:00');
        IF @dtEnd IS NOT NULL
            SET @dtEnd = CONVERT(DATETIME, CONVERT(CHAR(10), @dtEnd, 120) + ' ' + '23:59:59');

        SELECT  @ProductId = DefaultProductId
        FROM    ProductRoot
        WHERE   ProductName = @ProductName;

        IF ISNULL(@MLotSN, '') = '' AND ISNULL(@ProductId, '') = '' AND ISNULL(@DateCode, '') = '' AND ISNULL(@VendorId, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请输入查询条件!';
            RETURN -1;
        END;

        -- V5：按参数是否为空拼接条件（可 SARG）
        -- @WhereHit：a 侧条件，HitLots 与主查询共用
        -- @Where1：分支一（无别名表名）用
        -- @Where2：分支二（a/b 别名）用
        SET @WhereHit = N'';
        IF ISNULL(@MLotSN, '') <> ''
            SET @WhereHit = @WhereHit + N' AND a.LotSN = @pMLotSN';
        IF ISNULL(@ProductId, '') <> ''
            SET @WhereHit = @WhereHit + N' AND a.LotProductId = @pProductId';
        IF @dtStart IS NOT NULL
            SET @WhereHit = @WhereHit + N' AND a.CreateDate >= @pStartTime';
        IF @dtEnd IS NOT NULL
            SET @WhereHit = @WhereHit + N' AND a.CreateDate <= @pEndTime';

        SET @Where1 = N'';
        IF ISNULL(@MLotSN, '') <> ''
            SET @Where1 = @Where1 + N' AND MOLotOnRecord.LotSN = @pMLotSN';
        IF ISNULL(@ProductId, '') <> ''
            SET @Where1 = @Where1 + N' AND MOLotOnRecord.LotProductId = @pProductId';
        IF @dtStart IS NOT NULL
            SET @Where1 = @Where1 + N' AND MOLotOnRecord.CreateDate >= @pStartTime';
        IF @dtEnd IS NOT NULL
            SET @Where1 = @Where1 + N' AND MOLotOnRecord.CreateDate <= @pEndTime';
        IF ISNULL(@DateCode, '') <> ''
            SET @Where1 = @Where1 + N' AND WW_RMInventory.ProductionDateCode = @pDateCode';
        IF ISNULL(@VendorId, '') <> ''
            SET @Where1 = @Where1 + N' AND WW_RMInventory.VendorId = @pVendorId';
        IF ISNULL(@ProductionLotNO, '') <> ''
            SET @Where1 = @Where1 + N' AND WW_RMInventory.ProductionLotNO = @pProductionLotNO';

        SET @Where2 = @WhereHit;
        IF ISNULL(@DateCode, '') <> ''
            SET @Where2 = @Where2 + N' AND b.ProductionDateCode = @pDateCode';
        IF ISNULL(@VendorId, '') <> ''
            SET @Where2 = @Where2 + N' AND b.VendorId = @pVendorId';
        IF ISNULL(@ProductionLotNO, '') <> ''
            SET @Where2 = @Where2 + N' AND b.ProductionLotNO = @pProductionLotNO';

        IF ISNULL(@I_Sender, '') = 'MaterialAssIssueQuery'
        BEGIN
            SET @SqlMain = N'
SELECT DISTINCT
        ProductRoot.ProductName, Product.ProductDescription, RIGHT(MO.MOName, 10) AS Moname,
        MOLotOnRecord.BeginQty, MOLotOnRecord.UnLoadQty, MOLotOnRecord.MachineNumber, MOLotOnRecord.Side,
        MOLotOnRecord.SLotNO, WW_RMInventory.LotQty, WW_RMInventory.ProductionDateCode,
        WW_RMInventory.ProductionLotNO, Vendor.VendorName + '' '' + Vendor.VendorAbbr AS VendorName
FROM    MOLotOnRecord(NOLOCK)
LEFT JOIN WW_RMInventory(NOLOCK) ON WW_RMInventory.LotSN = MOLotOnRecord.LotSN
LEFT JOIN MO(NOLOCK) ON MO.MOId = MOLotOnRecord.MOId
LEFT JOIN Product (NOLOCK) ON Product.ProductId = MOLotOnRecord.ProductId
LEFT JOIN ProductRoot(NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId
LEFT JOIN Vendor(NOLOCK) ON Vendor.VendorId = WW_RMInventory.VendorId
LEFT JOIN dbo.ProductTask (NOLOCK) ON ProductTask.RelateSN = WW_RMInventory.LotSN
WHERE   1 = 1'
                + @Where1
                + N' OPTION (RECOMPILE);';

            EXEC sys.sp_executesql
                @SqlMain,
                N'@pMLotSN NVARCHAR(50), @pProductId CHAR(12), @pDateCode NVARCHAR(50),
                  @pVendorId CHAR(12), @pProductionLotNO NVARCHAR(50),
                  @pStartTime DATETIME, @pEndTime DATETIME',
                @pMLotSN = @MLotSN,
                @pProductId = @ProductId,
                @pDateCode = @DateCode,
                @pVendorId = @VendorId,
                @pProductionLotNO = @ProductionLotNO,
                @pStartTime = @dtStart,
                @pEndTime = @dtEnd;

            SET @EndTime = GETDATE();
        END;

        IF ISNULL(@I_Sender, '') = 'MaterialBackDetailQuery'
        BEGIN
            SET @SqlHit = N'
;WITH HitLots AS
(
    -- 本次查询命中的批号集合（与主查询 WHERE 条件同口径）
    SELECT DISTINCT a.LotSN
    FROM    dbo.MOLotOnRecord a WITH ( NOLOCK )
    WHERE   1 = 1'
                + @WhereHit
                + N'
),
-- V3: 拆分链全链回溯，RootLotSN = 锚点（查询批号）批号，贯穿全链传递
Chain AS
(
    SELECT  w.LotSN, w.LotSN AS RootLotSN, w.OriginalLotSN, 0 AS Lvl
    FROM    dbo.WW_RMInventory w WITH ( NOLOCK )
    WHERE   w.LotSN IN ( SELECT LotSN FROM HitLots )
    UNION ALL
    SELECT  w.LotSN, c.RootLotSN, w.OriginalLotSN, c.Lvl + 1
    FROM    Chain c
    JOIN    dbo.WW_RMInventory w WITH ( NOLOCK )
            ON w.LotSN = c.OriginalLotSN
           AND ISNULL(c.OriginalLotSN, '''') <> ''''
           AND c.OriginalLotSN <> c.LotSN
    WHERE   c.Lvl < 20
),
-- V3: 链上任一级 ProductTask 命中即取，按 RootLotSN 归组（映射回查询批号）
ReelMap AS
(
    SELECT  c.RootLotSN,
            MAX(pt.reelId)       AS reelId,
            MAX(pt.itemBarcode)  AS itemBarcode
    FROM    Chain c
    JOIN    dbo.ProductTask pt WITH ( NOLOCK )
            ON pt.RelateSN = c.LotSN
           AND ISNULL(pt.reelId, '''') <> ''''
    GROUP BY c.RootLotSN
),
-- V3: 链上任一级 WW_RMinventoryExt 命中即取，按 RootLotSN 归组
ExtMap AS
(
    SELECT  c.RootLotSN, MIN(e.VendorSn) AS VendorSn
    FROM    Chain c
    JOIN    dbo.WW_RMinventoryExt e WITH ( NOLOCK )
            ON e.Lotsn = c.LotSN
           AND ISNULL(e.VendorSn, '''') <> ''''
    GROUP BY c.RootLotSN
)
SELECT DISTINCT
        a.CreateDate, d.prdname AS ProductName, d.ProductDescription, h.CustomerName, c.SOName,
        RIGHT(c.MOName, 10) AS MOName, c.MOQtyRequired, a.LotSN, e.prdname AS LotProductName, a.BeginQty,
        a.UnLoadQty, a.MachineNumber, a.Side, a.SLotNO, b.LotQty, b.ProductionDateCode,
        f.VendorName + '' '' + f.VendorAbbr AS VendorName,
        -- V3: 优先全链 reelId（含本批号与全部祖先批号），否则退回原逻辑
        CASE WHEN rm.reelId IS NOT NULL
             THEN rm.reelId
             ELSE b.ProductionLotNO END AS ProductionLotNO,
        -- V3: 优先全链 itemBarcode，其次全链 VendorSn，最后保留 V1 的 IC 标签分支
        CASE WHEN rm.itemBarcode IS NOT NULL
             THEN rm.itemBarcode
             WHEN em.VendorSn IS NOT NULL
             THEN em.VendorSn
             WHEN ISNULL(we.VendorSn, '''') <> '''' THEN we.VendorSn
             WHEN ext.VendorSn <> '''' THEN ext.VendorSn
             WHEN exti.VendorSn <> '''' THEN exti.VendorSn
             ELSE wwr.VendorSn END AS vendorsn
FROM    dbo.MOLotOnRecord a WITH ( NOLOCK )
LEFT JOIN dbo.WW_RMInventory b WITH ( NOLOCK ) ON b.LotSN = a.LotSN
LEFT JOIN dbo.MO c WITH ( NOLOCK ) ON c.MOId = a.MOId
LEFT JOIN dbo.Product d WITH ( NOLOCK ) ON d.ProductId = a.ProductId
LEFT JOIN dbo.Product e WITH ( NOLOCK ) ON e.ProductId = a.LotProductId
LEFT JOIN dbo.Vendor f WITH ( NOLOCK ) ON f.VendorId = b.VendorId
LEFT JOIN dbo.WW_RMinventoryExt we WITH ( NOLOCK ) ON b.WWId = we.WWID
-- V3 新增：全链 reelId / VendorSn 映射（按 RootLotSN 关联查询批号）
LEFT JOIN ReelMap rm WITH ( NOLOCK ) ON rm.RootLotSN = a.LotSN
LEFT JOIN ExtMap  em WITH ( NOLOCK ) ON em.RootLotSN = a.LotSN
-- V1 原有分支保留（IC 标签 / 一级拆分），作为兜底
LEFT JOIN dbo.MergeRmSn mr (NOLOCK) ON mr.ParentenSn = a.LotSN
LEFT JOIN dbo.WW_RMinventoryExt wwr (NOLOCK) ON wwr.Lotsn = mr.Lotsn AND wwr.VendorSn <> ''''
LEFT JOIN dbo.WW_RMInventory wwm (NOLOCK) ON wwm.LotSN = a.LotSN
LEFT JOIN dbo.WW_RMinventoryExt ext (NOLOCK) ON ext.Lotsn = wwm.OriginalLotSN AND ext.VendorSn <> ''''
LEFT JOIN dbo.MergeRmSn mri (NOLOCK) ON mri.ParentenSn = a.LotSN
LEFT JOIN dbo.WW_RMInventory wwmi (NOLOCK) ON wwmi.LotSN = mri.LotSN AND wwmi.OriginalLotSN <> ''''
LEFT JOIN dbo.WW_RMinventoryExt exti (NOLOCK) ON exti.Lotsn = wwmi.OriginalLotSN AND exti.VendorSn <> ''''
LEFT JOIN dbo.SO g WITH ( NOLOCK ) ON g.SOName = c.SOName
LEFT JOIN dbo.Customer h WITH ( NOLOCK ) ON h.CustomerId = g.CustomerId
WHERE   1 = 1'
                + @Where2
                + N' OPTION ( MAXRECURSION 100, RECOMPILE );';

            EXEC sys.sp_executesql
                @SqlHit,
                N'@pMLotSN NVARCHAR(50), @pProductId CHAR(12), @pDateCode NVARCHAR(50),
                  @pVendorId CHAR(12), @pProductionLotNO NVARCHAR(50),
                  @pStartTime DATETIME, @pEndTime DATETIME',
                @pMLotSN = @MLotSN,
                @pProductId = @ProductId,
                @pDateCode = @DateCode,
                @pVendorId = @VendorId,
                @pProductionLotNO = @ProductionLotNO,
                @pStartTime = @dtStart,
                @pEndTime = @dtEnd;

            SET @EndTime = GETDATE();
        END;

        SET @I_ReturnMessage = 'ServerMessage:查询完成，耗时 ' + CAST(DATEDIFF(SECOND, @StartTime, @EndTime) AS VARCHAR) + ' 秒.';

        RETURN 0;
    END TRY
    BEGIN CATCH
        IF OBJECT_ID(N'dbo.SqlProcedureIssueLog', N'U') IS NOT NULL
        BEGIN
            INSERT INTO dbo.SqlProcedureIssueLog (
                ProcName, IssueType, StepCode, Message,
                ErrNumber, ErrLine, ErrMessage, OrBitUserId
            )
            VALUES (
                'MaterialAssIssueQuerydoMethod', N'SQL_EXCEPTION', N'CATCH',
                N'ISQU 物料追溯查询异常', ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), @I_OrBitUserId
            );
        END;

        SET @I_ReturnMessage = 'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
