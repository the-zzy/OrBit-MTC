/* ============================================================================
   MaterialAssIssueQuerydoMethod  V3
   深圳基板 MES - ISQU 物料追溯查询 - 拆分批号不显示 ReelId 修复（修正 V2 关联键 bug）
   ----------------------------------------------------------------------------
   【V2 遗留 bug（本版修正）】
     V2 的 Chain 递归只携带每一级节点自己的 LotSN，ReelMap/ExtMap 按
     「命中节点自己的 LotSN」分组，但外层却用  rm.LotSN = a.LotSN
     （= 拆分批号本身）关联。当 reelId 挂在链上祖先批号时（如
     RMES0005044189 -> RDZTEC0000005552 -> RDZTEC0000003756，reelId 在链顶），
     ReelMap 的键 = RDZTEC0000003756，永远 join 不回 RMES0005044189，
     结果回退显示 ProductionLotNO(20260814)。只有 ProductTask 直接挂在
     批号本身的卷能显示 —— 与 2026-11-03 界面复现现象完全一致。

   【V3 方案】
     Chain 递归新增 RootLotSN 列（锚点批号贯穿全链传递），ReelMap/ExtMap
     改按 RootLotSN 分组，外层用 RootLotSN = a.LotSN 关联 —— 链上任意一级
     命中都能映射回查询批号本身。已在库内用 RMES0005044189 实测：
       V2 输出 20260814（错）；V3 输出 0BH9942512030000BM / 220027248956（对）。

   【执行说明】
     - 仅替换 dbo.MaterialAssIssueQuerydoMethod 过程定义，不改表、不改数据。
     - 执行前建议备份现有定义：
       SELECT definition FROM sys.sql_modules
       WHERE object_id=OBJECT_ID('dbo.MaterialAssIssueQuerydoMethod');
     - 参数列表与 V1/V2 完全一致，未增删改任何参数。
     - 入参清单（与 V1/V2 一致）：
       @I_Sender nvarchar(200), @I_ReturnMessage nvarchar(max) OUTPUT,
       @I_VoiceMessage nvarchar(50) OUTPUT, @I_ExceptionFieldName nvarchar(100) OUTPUT,
       @I_LanguageId char(1), @I_PlugInCommand varchar(5), @I_OrBitUserId char(12),
       @I_OrBitUserName nvarchar(100), @I_ResourceId char(12), @I_ResourceName nvarchar(100),
       @I_PKid char(12), @I_ParentPKId char(12), @I_Parameter nvarchar(100),
       @MLotSN nvarchar(50), @ProductId char(12), @DateCode nvarchar(50),
       @VendorId char(12), @ProductName varchar(100), @ProductionLotNO nvarchar(50)

   【验证样例】RMES0005044189
     拆分链: RMES0005044189 -> RDZTEC0000005552 -> RDZTEC0000003756
     V3 预期: 生产批次列 = 0BH9942512030000BM（reelId，挂链顶）
              vendorsn 列 = 220027248956（itemBarcode）
     V2 现状: 生产批次列 = 20260814（日期，错位）, vendorsn = 空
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
    @ProductName VARCHAR(100),
    @ProductionLotNO NVARCHAR(50) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @StartTime DATETIME;
    DECLARE @EndTime DATETIME;

    SET @StartTime = GETDATE();
    SET @EndTime = GETDATE();

    SELECT  @ProductId = DefaultProductId
    FROM    ProductRoot
    WHERE   ProductName = @ProductName;

    IF ISNULL(@MLotSN, '') = '' AND ISNULL(@ProductId, '') = '' AND ISNULL(@DateCode, '') = '' AND ISNULL(@VendorId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入查询条件!';
        RETURN -1;
    END;

    IF ISNULL(@I_Sender, '') = 'MaterialAssIssueQuery'
    BEGIN
        SELECT DISTINCT
                ProductRoot.ProductName, Product.ProductDescription, RIGHT(MO.MOName, 10) AS Moname,
                MOLotOnRecord.BeginQty, MOLotOnRecord.UnLoadQty, MOLotOnRecord.MachineNumber, MOLotOnRecord.Side,
                MOLotOnRecord.SLotNO, WW_RMInventory.LotQty, WW_RMInventory.ProductionDateCode,
                WW_RMInventory.ProductionLotNO, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName
        FROM    MOLotOnRecord(NOLOCK)
        LEFT JOIN WW_RMInventory(NOLOCK) ON WW_RMInventory.LotSN = MOLotOnRecord.LotSN
        LEFT JOIN MO(NOLOCK) ON MO.MOId = MOLotOnRecord.MOId
        LEFT JOIN Product (NOLOCK) ON Product.ProductId = MOLotOnRecord.ProductId
        LEFT JOIN ProductRoot(NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId
        LEFT JOIN Vendor(NOLOCK) ON Vendor.VendorId = WW_RMInventory.VendorId
        LEFT JOIN dbo.ProductTask (NOLOCK) ON ProductTask.RelateSN = WW_RMInventory.LotSN
        WHERE   (
                  MOLotOnRecord.LotSN = @MLotSN OR @MLotSN = ''
                ) AND (
                        MOLotOnRecord.LotProductId = @ProductId OR @ProductId = ''
                      ) AND (
                              WW_RMInventory.ProductionDateCode = @DateCode OR @DateCode = ''
                            ) AND (
                                    WW_RMInventory.VendorId = @VendorId OR @VendorId = ''
                                  ) AND (
                                    WW_RMInventory.ProductionLotNO = @ProductionLotNO OR @ProductionLotNO = ''
                                 );

        SET @EndTime = GETDATE();
    END;

    IF ISNULL(@I_Sender, '') = 'MaterialBackDetailQuery'
    BEGIN
        ;WITH HitLots AS
        (
            -- 本次查询命中的批号集合（与主查询 WHERE 条件同口径）
            SELECT DISTINCT a.LotSN
            FROM    dbo.MOLotOnRecord a WITH ( NOLOCK )
            WHERE   ( a.LotSN = @MLotSN OR @MLotSN = '' )
              AND   ( a.LotProductId = @ProductId OR @ProductId = '' )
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
                   AND ISNULL(c.OriginalLotSN, '') <> ''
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
                   AND ISNULL(pt.reelId, '') <> ''
            GROUP BY c.RootLotSN
        ),
        -- V3: 链上任一级 WW_RMinventoryExt 命中即取，按 RootLotSN 归组
        ExtMap AS
        (
            SELECT  c.RootLotSN, MIN(e.VendorSn) AS VendorSn
            FROM    Chain c
            JOIN    dbo.WW_RMinventoryExt e WITH ( NOLOCK )
                    ON e.Lotsn = c.LotSN
                   AND ISNULL(e.VendorSn, '') <> ''
            GROUP BY c.RootLotSN
        )
        SELECT DISTINCT
                a.CreateDate, d.prdname AS ProductName, d.ProductDescription, h.CustomerName, c.SOName,
                RIGHT(c.MOName, 10) AS MOName, c.MOQtyRequired, a.LotSN, e.prdname AS LotProductName, a.BeginQty,
                a.UnLoadQty, a.MachineNumber, a.Side, a.SLotNO, b.LotQty, b.ProductionDateCode,
                f.VendorName + ' ' + f.VendorAbbr AS VendorName,
                -- V3: 优先全链 reelId（含本批号与全部祖先批号），否则退回原逻辑
                CASE WHEN rm.reelId IS NOT NULL
                     THEN rm.reelId
                     ELSE b.ProductionLotNO END AS ProductionLotNO,
                -- V3: 优先全链 itemBarcode，其次全链 VendorSn，最后保留 V1 的 IC 标签分支
                CASE WHEN rm.itemBarcode IS NOT NULL
                     THEN rm.itemBarcode
                     WHEN em.VendorSn IS NOT NULL
                     THEN em.VendorSn
                     WHEN ISNULL(we.VendorSn, '') <> '' THEN we.VendorSn
                     WHEN ext.VendorSn <> '' THEN ext.VendorSn
                     WHEN exti.VendorSn <> '' THEN exti.VendorSn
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
        LEFT JOIN dbo.WW_RMinventoryExt wwr (NOLOCK) ON wwr.Lotsn = mr.Lotsn AND wwr.VendorSn <> ''
        LEFT JOIN dbo.WW_RMInventory wwm (NOLOCK) ON wwm.LotSN = a.LotSN
        LEFT JOIN dbo.WW_RMinventoryExt ext (NOLOCK) ON ext.Lotsn = wwm.OriginalLotSN AND ext.VendorSn <> ''
        LEFT JOIN dbo.MergeRmSn mri (NOLOCK) ON mri.ParentenSn = a.LotSN
        LEFT JOIN dbo.WW_RMInventory wwmi (NOLOCK) ON wwmi.LotSN = mri.LotSN AND wwmi.OriginalLotSN <> ''
        LEFT JOIN dbo.WW_RMinventoryExt exti (NOLOCK) ON exti.Lotsn = wwmi.OriginalLotSN AND exti.VendorSn <> ''
        LEFT JOIN dbo.SO g WITH ( NOLOCK ) ON g.SOName = c.SOName
        LEFT JOIN dbo.Customer h WITH ( NOLOCK ) ON h.CustomerId = g.CustomerId
        WHERE   (
                  a.LotSN = @MLotSN OR @MLotSN = ''
                ) AND (
                        a.LotProductId = @ProductId OR @ProductId = ''
                      ) AND (
                              b.ProductionDateCode = @DateCode OR @DateCode = ''
                            ) AND (
                                    b.VendorId = @VendorId OR @VendorId = ''
                                  ) AND (
                                    b.ProductionLotNO = @ProductionLotNO OR @ProductionLotNO = ''
                                  )
        OPTION ( MAXRECURSION 100 );

        SET @EndTime = GETDATE();
    END;

    SET @I_ReturnMessage = 'ServerMessage:查询完成，耗时 ' + CAST(DATEDIFF(SECOND, @StartTime, @EndTime) AS VARCHAR) + ' 秒.';

    RETURN 0;
END;
