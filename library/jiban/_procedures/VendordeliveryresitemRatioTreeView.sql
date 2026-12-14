-- =============================================
-- Author:      Trae AI
-- Create Date: 2025-04-07
-- Description: 查询打叉板数量统计存储过程
--              1. 查询指定时间范围内的打叉板数量占本批次收货数量的比例
--              2. 查询指定时间范围内的累计打叉板数量占整个采购单数量的比例
--              3. 支持按产品前缀筛选
-- Parameters:  
--              @StartDate - 开始日期，默认为昨天
--              @EndDate - 结束日期，默认为开始日期后一天
--              @ProductPrefix - 产品前缀，默认为'303%'
-- =============================================


CREATE  PROCEDURE [dbo].[VendordeliveryresitemRatioTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.


AS
BEGIN
    SET NOCOUNT ON;

	DECLARE     @StartDate DATETIME = '',
    @EndDate DATETIME = '',
    @ProductPrefix VARCHAR(50) = '303%'


    -- 设置默认日期范围为昨天

		SELECT   a.VendorDeliveryresItemId,
		    POName,
		    ProductName,
			v.VendorAbbr,
		    ProductDescription,
		    ItemQtyRequired,
		    ItemQtyReceived,
		    Deliveryordername,
		    a.LotSN,
			b.lotqty,
		    a.ProductionDateCode AS '生产批次',
		    a.ProductionLotNO AS '生产批次2',
				ISNULL(b.CrossOutQty,0) AS '打叉数量',
		    CrossedPanelRatio AS '打叉板批比例',
		    TotalCrossedRatio AS '打叉板订单比例',
		    a.CreateDate,
		    ReportDate AS '报表日期',
			
				 CASE WHEN CAST( REPLACE(CrossedPanelRatio,'%','') AS FLOAT)  > 2 THEN '[RowColor:X8]'
                     WHEN CAST( REPLACE(TotalCrossedRatio,'%','') AS FLOAT)  > 2  THEN '[RowColor:X8]'
                     ELSE ''
                END AS ColorControlId 
				FROM VendorDeliveryResItemRatio a 
				LEFT JOIN dbo.VendorDeliveryItemLot b ON b.LotSN = a.LotSN
				LEFT JOIN dbo.Vendor v ON v.VendorId = b.VendorId

		RETURN 0;


    


 --   -- 创建临时表存储PO级别的统计
 --   CREATE TABLE #POStats (
 --       POItemId CHAR(12),
 --       TotalRequiredQty INT,
 --       CrossedPanelQty INT,
 --       TotalCrossedRatio VARCHAR(20)
 --   );
 --   -- 修改临时表结构，增加POItemId字段
 --   CREATE TABLE #BatchStats (
 --       Deliveryordername VARCHAR(100),
 --       VendorDeliveryresItemId CHAR(12),
 --       POItemId CHAR(12),
 --       TotalLotQty INT,
 --       CrossedPanelQty INT,
 --       CrossedPanelRatio VARCHAR(20),
 --       PRIMARY KEY (VendorDeliveryresItemId, POItemId)
 --   );

 --   -- 插入批次级别统计数据
 --   INSERT INTO #BatchStats
 --   (
 --       Deliveryordername,
 --       VendorDeliveryresItemId,
 --       POItemId,
 --       TotalLotQty,
 --       CrossedPanelQty,
 --       CrossedPanelRatio
 --   )
 --   SELECT 
 --       res.Deliveryordername,
 --       a.VendorDeliveryresItemId,
 --       a.POItemId,
 --       SUM(a.LotQty) AS TotalLotQty,
 --       SUM(CASE 
 --           WHEN RIGHT(a.ProductionLotNO, 3) IN ('(X)', '{X}') 
 --           THEN b.MaxLotQty - a.LotQty 
 --           ELSE 0 
 --       END) AS CrossedPanelQty,
 --       CONVERT(VARCHAR(20), 
 --           CAST(CASE 
 --               WHEN SUM(a.LotQty) = 0 THEN 0
 --               ELSE SUM(CASE 
 --                   WHEN RIGHT(a.ProductionLotNO, 3) IN ('(X)', '{X}') 
 --                   THEN b.MaxLotQty - a.LotQty 
 --                   ELSE 0 
 --               END) * 100.0 / SUM(a.LotQty)
 --           END AS DECIMAL(10,2))
 --       ) + '%' AS CrossedPanelRatio
 --   FROM dbo.VendorDeliveryItemlot a WITH(NOLOCK)
 --   INNER JOIN (
 --       SELECT 
 --           VendorDeliveryresItemId,
 --           POItemId,
 --           MAX(LotQty) AS MaxLotQty
 --       FROM dbo.VendorDeliveryItemlot WITH(NOLOCK)
 --       WHERE IsCancel = 0
 --       GROUP BY VendorDeliveryresItemId, POItemId
 --   ) b ON b.VendorDeliveryResItemid = a.VendorDeliveryResItemid 
 --       AND b.POItemId = a.POItemId
 --   INNER JOIN dbo.VendorDeliveryRes res WITH(NOLOCK) 
 --       ON res.VendorDeliveryResId = a.VendorDeliveryResid
 --   INNER JOIN dbo.Vendordeliveryresitem vri WITH(NOLOCK) 
 --       ON vri.Vendordeliveryresitemid = a.VendorDeliveryresItemid
 --   INNER JOIN product p WITH(NOLOCK) 
 --       ON p.ProductId = vri.Productid
 --   WHERE res.CreateDate >= @StartDate 
 --       AND res.CreateDate < @EndDate
 --       AND p.prdname LIKE @ProductPrefix 
 --       AND a.IsCancel = 0
 --   GROUP BY 
 --       res.Deliveryordername, 
 --       a.VendorDeliveryresItemId,
 --       a.POItemId;

	----SELECT * FROM #BatchStats ORDER BY VendorDeliveryresItemId


 --   -- 创建临时表存储符合条件的POItemId
 --   CREATE TABLE #ValidPOItems (
 --       POItemId CHAR(12) PRIMARY KEY
 --   );

 --   -- 获取日期范围内的所有相关POItemId
 --   INSERT INTO #ValidPOItems
 --   (
 --       POItemId
 --   )
 --   SELECT DISTINCT a.POItemId
 --   FROM VendorDeliveryItemlot a
 --   INNER JOIN dbo.VendorDeliveryRes res ON res.VendorDeliveryResId = a.VendorDeliveryResid
 --   INNER JOIN dbo.Vendordeliveryresitem vri ON vri.Vendordeliveryresitemid = a.VendorDeliveryresItemid
 --   INNER JOIN product prod ON prod.ProductId = vri.Productid
 --   WHERE res.CreateDate >= @StartDate 
 --       AND res.CreateDate < @EndDate
 --       AND prod.prdname LIKE @ProductPrefix
 --       AND a.POItemId IS NOT NULL 
 --       AND a.IsCancel = 0;


 --   -- 插入PO级别统计数据（基于获取的POItemId统计所有相关记录）
 --   INSERT INTO #POStats
 --   (
 --       POItemId,
 --       TotalRequiredQty,
 --       CrossedPanelQty,
 --       TotalCrossedRatio
 --   )

 --   SELECT 
 --       v.POItemId,
 --       MAX(p.ItemQtyRequired),
 --       SUM(CASE 
 --           WHEN RIGHT(a.ProductionLotNO, 3) IN ('(X)', '{X}') 
 --           THEN b.MaxLotQty - a.LotQty 
 --           ELSE 0 
 --       END),
 --       CONVERT(VARCHAR(20), 
 --           CAST(SUM(CASE 
 --               WHEN RIGHT(a.ProductionLotNO, 3) IN ('(X)', '{X}') 
 --               THEN b.MaxLotQty - a.LotQty 
 --               ELSE 0 
 --           END) * 100.0 / NULLIF(SUM(a.LotQty), 0) AS DECIMAL(10,2))
 --       ) + '%'
 --   FROM #ValidPOItems v
 --   INNER JOIN VendorDeliveryItemlot a ON v.POItemId = a.POItemId
 --   INNER JOIN (
 --       SELECT 
 --           POItemId,
 --           MAX(LotQty) AS MaxLotQty
 --       FROM dbo.VendorDeliveryItemlot
 --       WHERE POItemId IS NOT NULL 
 --       AND IsCancel = 0
 --       GROUP BY POItemId
 --   ) b ON b.POItemId = a.POItemId
 --   INNER JOIN poitem p ON p.POItemId = a.POItemId
 --   WHERE a.IsCancel = 0
 --   GROUP BY v.POItemId;



	----SELECT * FROM #POStats

 --   -- 返回最终结果
	--INSERT INTO dbo.VendorDeliveryResItemRatio
	--(
	--    VendorDeliveryresItemId,
	--    POName,
	--    ProductName,
	--    ProductDescription,
	--    ItemQtyRequired,
	--    ItemQtyReceived,
	--    Deliveryordername,
	--    LotSN,
	--    ProductionDateCode,
	--    ProductionLotNO,
	--    CrossedPanelRatio,
	--    TotalCrossedRatio,
	--    CreateDate,
	--    ReportDate,
	--    CrossedPanelQty
	--)
 --   SELECT 
	--bs.VendorDeliveryresItemId,
 --       po.POName,
 --       p.prdname AS ProductName,
 --       p.ProductDescription,
 --       poi.ItemQtyRequired,
 --       poi.ItemQtyReceived,
 --       res.Deliveryordername,
 --       vl.LotSN,
 --       vl.ProductionDateCode ,
 --       vl.ProductionLotNO ,
 --       bs.CrossedPanelRatio ,
     
 --     --  bs.VendorDeliveryresItemId,
 --       ps.TotalCrossedRatio,
	--	GETDATE() AS CreateDate,
	--	CONVERT(VARCHAR(100),@StartDate,23) AS ReportDate,   bs.CrossedPanelQty
	--	    --CASE WHEN CAST( REPLACE(CrossedPanelRatio,'%','') AS FLOAT)  > 2 THEN '[RowColor:X8]'
 --     --               WHEN CAST( REPLACE(TotalCrossedRatio,'%','') AS FLOAT)  > 2  THEN '[RowColor:X8]'
 --     --               ELSE ''
 --     --          END AS ColorControlId
 --     --  ps.CrossedPanelQty,
 --     --  vl.POItemId
 --   FROM dbo.VendorDeliveryItemlot vl WITH(NOLOCK)
 --   LEFT JOIN dbo.Vendordeliveryresitem vri WITH(NOLOCK)
 --       ON vri.Vendordeliveryresitemid = vl.VendorDeliveryresItemId
 --   LEFT JOIN dbo.VendorDeliveryRes res WITH(NOLOCK)
 --       ON res.VendorDeliveryResId = vl.VendorDeliveryResId
 --   LEFT JOIN dbo.POItem poi WITH(NOLOCK)
 --       ON poi.POItemId = vl.POItemId
 --   LEFT JOIN dbo.po WITH(NOLOCK)
 --       ON po.POId = poi.POId
 --   LEFT JOIN dbo.product p WITH(NOLOCK)
 --       ON p.ProductId = poi.ProductId
 --   LEFT JOIN #BatchStats bs 
 --       ON bs.VendorDeliveryresItemId = vl.VendorDeliveryresItemId
 --       AND bs.POItemId = vl.POItemId
 --   LEFT JOIN #POStats ps 
 --       ON ps.POItemId = vl.POItemId
 --   WHERE vl.IsCancel = 0
 --       AND res.CreateDate >= @StartDate 
 --       AND res.CreateDate < @EndDate
 --       AND p.prdname LIKE @ProductPrefix
 --   ORDER BY po.POName, p.prdname;

	--	SELECT   a.VendorDeliveryresItemId,
	--	    POName,
	--	    ProductName,
	--		v.VendorAbbr,
	--	    ProductDescription,
	--	    ItemQtyRequired,
	--	    ItemQtyReceived,
	--	    Deliveryordername,
	--	    a.LotSN,

	--	    a.ProductionDateCode AS '生产批次',
	--	    a.ProductionLotNO AS '生产批次2',
	--		a.CrossedPanelQty AS '打叉数量',
	--	    CrossedPanelRatio AS '打叉板批比例',
	--	    TotalCrossedRatio AS '打叉板订单比例',
	--	    a.CreateDate,
	--	    ReportDate AS '报表日期',
			
	--			 CASE WHEN CAST( REPLACE(CrossedPanelRatio,'%','') AS FLOAT)  > 2 THEN '[RowColor:X8]'
 --                    WHEN CAST( REPLACE(TotalCrossedRatio,'%','') AS FLOAT)  > 2  THEN '[RowColor:X8]'
 --                    ELSE ''
 --               END AS ColorControlId FROM VendorDeliveryResItemRatio a LEFT JOIN dbo.VendorDeliveryItemLot b ON b.LotSN = a.LotSN
	--			LEFT JOIN dbo.Vendor v ON v.VendorId = b.VendorId

 --   -- 清理临时表
 --   DROP TABLE #BatchStats;
 --   DROP TABLE #POStats;

	--    -- 在使用完后删除临时表
 --   DROP TABLE #ValidPOItems;

END;

