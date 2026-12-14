-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
CREATE PROCEDURE [dbo].[StockListICDSItemMainView] 
	@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	DECLARE @StockListId CHAR(12);

	SELECT @StockListId = StockListId FROM StockListItem WHERE StockListItemId = @I_PKId
	
	
    DECLARE @TempMOList TABLE
        (
          MOID CHAR(12) ,
          MOName VARCHAR(20) ,
          StockListId CHAR(12),
		  BoardFace VARCHAR(10)
        );

    INSERT  INTO @TempMOList ( MOID, MOName, StockListId )
            SELECT  DISTINCT
                    a.MOId, RIGHT(b.MOName, 10) MOName, a.StockListId
            FROM    StockList_MO a WITH ( NOLOCK )
            LEFT JOIN dbo.MO b WITH ( NOLOCK ) ON b.MOId = a.MOId
            WHERE   StockListId = @StockListId;

		 
	SELECT t1.StockListItemId, t1.StockListId, t1.ProductId, t1.ProductTypeName, t1.ProductName, t1.ProductDescription, t1.QtyRequired, 
	        	t1.[发料状态], t1.QtyIssued, t1.[未发数], SUM(t2.Qty) as '点收数量', 
	        	CASE WHEN SUM(t2.Qty) = 0 THEN '未点收'
		        	 WHEN SUM(t2.Qty) = t1.QtyIssued THEN '全部点收'
					 WHEN SUM(t2.Qty) < t1.QtyIssued THEN '部分点收'
					 ELSE '未点收'
					 END AS [点收状态],
	        	
	        	t1.UOMName, t1.WHPerson
	        FROM 
	        (
	        	SELECT  StockListItem.StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
	                    ProductDescription, SUM(MOItem.ItemQtyRequired) AS QtyRequired,
						CASE 
						WHEN StockListItem.QtyIssued=SUM(MOItem.ItemQtyRequired) THEN '全部发料'
						WHEN StockListItem.QtyIssued<SUM(MOItem.ItemQtyRequired)  AND StockListItem.QtyIssued > 0 THEN '部分发料'
						ELSE '未发料'
						END AS [发料状态],
	                    CONVERT (FLOAT, StockListItem.QtyIssued) AS QtyIssued,
	                    CONVERT (FLOAT, SUM(MOItem.ItemQtyRequired)) - ISNULL(CONVERT (FLOAT, StockListItem.QtyIssued), 0)
	                    AS [未发数], MOItem.UOMId, UOMName, WHPerson
	            FROM    (
	                      SELECT    MOID, StockListId
	                      FROM      @TempMOList
	                    ) StockList_MO
	            INNER JOIN MO WITH ( NOLOCK ) ON MO.MOId = StockList_MO.MOID
	            INNER JOIN MOItem WITH ( NOLOCK ) ON MO.MOId = MOItem.MOId AND MOItem.ProductId <> MO.ProductId
	            LEFT JOIN StockListItem WITH ( NOLOCK ) ON StockListItem.StockListId = StockList_MO.StockListId AND StockListItem.ProductId = MOItem.ProductId
	            INNER JOIN Product WITH ( NOLOCK ) ON MOItem.ProductId = Product.ProductId
	            INNER JOIN ProductRoot WITH ( NOLOCK ) ON ProductRoot.ProductRootId = Product.ProductRootId
	            LEFT JOIN ProductTypeSTD WITH ( NOLOCK ) ON Product.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
	            INNER JOIN UOM WITH ( NOLOCK ) ON MOItem.UOMId = UOM.UOMId
				
	            WHERE StockListItem.StockListItemId = @I_PKId 
	   			AND MOItem.ItemQtyRequired > 0
	            AND (MOItem.DeleteFlag <> 'X' OR FeedBackQty > 0) 
	            AND ProductTypeSTD.ProductTypeName IN ( '烧录类' )
				AND (ProductRoot.ProductName LIKE '314%' OR ProductRoot.ProductName LIKE '[A-Za-z]%314%') 																 
	            GROUP BY StockListItem.StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
	                ProductDescription, QtyIssued, MOItem.UOMId, UOMName, WHPerson
	        ) t1
	        LEFT JOIN StockListICDS t2 ON t1.StockListId = t2.StockListId AND t1.ProductId = t2.ProductId
			--LEFT JOIN StockListItemLot t3 ON t2.LotSN = t3.LotSN
	        GROUP BY t1.StockListItemId, t1.StockListId, t1.ProductId, t1.ProductTypeName, t1.ProductName, t1.ProductDescription, t1.QtyRequired, 
	        	t1.[发料状态], t1.QtyIssued, t1.[未发数], t1.UOMName, t1.WHPerson

	return 0
END