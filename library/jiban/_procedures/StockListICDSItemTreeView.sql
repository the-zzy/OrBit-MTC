-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
CREATE PROCEDURE [dbo].[StockListICDSItemTreeView] 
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
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    DECLARE @WorkcenterId CHAR(12)= '';
    DECLARE @WorkcenterName NVARCHAR(50)= '';
    DECLARE @MOName VARCHAR(20)= '';  -- varchar(20)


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
            WHERE   StockListId = @I_ParentPKId;


    IF @I_ParentPKId <> ''
    BEGIN
		
        SELECT TOP 1
                @WorkcenterId = WorkcenterID
        FROM    StockList_MO
        WHERE   StockListId = @I_ParentPKId;

        SELECT  @WorkcenterName = WorkcenterName
        FROM    Workcenter
        WHERE   WorkcenterId = @WorkcenterId;

        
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
				
	            WHERE StockList_MO.StockListId = @I_ParentPKId 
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
            

            RETURN 0;
        

        /*SELECT  StockListItem.StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                ProductDescription, CONVERT (FLOAT, SUM(MOItem.ItemQtyRequired)) AS QtyRequired,StockList_MO.BoardFace as Side,
				CASE 
					WHEN StockListItem.QtyIssued=SUM(MOItem.ItemQtyRequired) THEN '全部发料'
					WHEN StockListItem.QtyIssued<SUM(MOItem.ItemQtyRequired)  AND StockListItem.QtyIssued > 0 THEN '部分发料'
					ELSE '未发料'
					END AS 发料状态,
				StockListICDS.ReceiveNumber as '点收数量',
				CASE 
					WHEN StockListItem.QtyIssued=StockListICDS.ReceiveNumber THEN '全部点收'
					WHEN StockListItem.QtyIssued>StockListICDS.ReceiveNumber  AND StockListItem.QtyIssued > 0 THEN '部分点收'
					ELSE '未点收'
					END AS 点收状态,
                CONVERT (FLOAT, StockListItem.QtyIssued) AS QtyIssued,
                CONVERT (FLOAT, SUM(MOItem.ItemQtyRequired)) - ISNULL(CONVERT (FLOAT, StockListItem.QtyIssued), 0) AS 未发数,
                MOItem.UOMId, UOMName, WHPerson
        FROM    (
                  SELECT    MOID, StockListId,BoardFace
                  FROM      @TempMOList
                ) StockList_MO
        INNER JOIN MO WITH ( NOLOCK ) ON MO.MOId = StockList_MO.MOID
        INNER JOIN MOItem WITH ( NOLOCK ) ON MO.MOId = MOItem.MOId AND MOItem.ProductId <> MO.ProductId
        LEFT JOIN StockListItem WITH ( NOLOCK ) ON StockListItem.StockListId = StockList_MO.StockListId AND StockListItem.ProductId = MOItem.ProductId
        INNER JOIN Product WITH ( NOLOCK ) ON MOItem.ProductId = Product.ProductId
        INNER JOIN ProductRoot WITH ( NOLOCK ) ON ProductRoot.ProductRootId = Product.ProductRootId
        LEFT JOIN ProductTypeSTD WITH ( NOLOCK ) ON Product.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
        INNER JOIN UOM WITH ( NOLOCK ) ON MOItem.UOMId = UOM.UOMId
		left JOIN StockListICDS ON StockListICDS.StockListItemId = StockListItem.StockListItemId
        WHERE   StockList_MO.StockListId = @I_ParentPKId and (
                                                               MOItem.DeleteFlag <> 'X' OR FeedBackQty > 0
                                                             ) AND (
                                                                     MOItem.ItemQtyRequired > 0 OR MOItem.ItemQtyIssued > 0
                                                                    ) AND ProductTypeSTD.ProductTypeName IN ( '烧录类' )
																   and (ProductRoot.ProductName LIKE '314%' OR ProductRoot.ProductName LIKE '[A-Za-z]%314%') 
																   
	--and Product.prdname LIKE '314%' OR Product.prdname LIKE '[A-Za-z]%314%'
        GROUP BY StockListItem.StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                ProductDescription, QtyIssued, MOItem.UOMId, UOMName, WHPerson,StockListICDS.ReceiveNumber,StockList_MO.BoardFace;*/


        RETURN 0;
    END;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
		 
        /*SELECT  StockListItem.StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
              ProductDescription, SUM(MOItem.ItemQtyRequired) AS QtyRequired,StockList_MO.BoardFace  as Side,
				CASE 
					WHEN StockListItem.QtyIssued=SUM(MOItem.ItemQtyRequired) THEN '全部发料'
					WHEN StockListItem.QtyIssued<SUM(MOItem.ItemQtyRequired)  AND StockListItem.QtyIssued > 0 THEN '部分发料'
					ELSE '未发料'
					END AS 发料状态,
				StockListICDS.ReceiveNumber as '点收数量',
				CASE 
					WHEN StockListItem.QtyIssued=StockListICDS.ReceiveNumber THEN '全部点收'
					WHEN StockListItem.QtyIssued>StockListICDS.ReceiveNumber  AND StockListItem.QtyIssued > 0 THEN '部分点收'
					ELSE '未点收'
					END AS 点收状态,
                CONVERT (FLOAT, StockListItem.QtyIssued) AS QtyIssued,
                CONVERT (FLOAT, SUM(MOItem.ItemQtyRequired)) - ISNULL(CONVERT (FLOAT, StockListItem.QtyIssued), 0) AS 未发数,
                MOItem.UOMId, UOMName, WHPerson
        FROM    (
                  SELECT DISTINCT
                            MOID, StockListId,BoardFace
             FROM      @TempMOList
                ) StockList_MO
        INNER JOIN MO WITH ( NOLOCK ) ON MO.MOId = StockList_MO.MOID
        INNER JOIN MOItem WITH ( NOLOCK ) ON MO.MOId = MOItem.MOId AND MOItem.ProductId <> MO.ProductId
        LEFT JOIN StockListItem WITH ( NOLOCK ) ON StockListItem.StockListId = StockList_MO.StockListId AND StockListItem.ProductId = MOItem.ProductId
        INNER JOIN Product WITH ( NOLOCK ) ON MOItem.ProductId = Product.ProductId
        INNER JOIN ProductRoot WITH ( NOLOCK ) ON ProductRoot.ProductRootId = Product.ProductRootId
        LEFT JOIN ProductTypeSTD WITH ( NOLOCK ) ON Product.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
        INNER JOIN UOM WITH ( NOLOCK ) ON MOItem.UOMId = UOM.UOMId
		left JOIN StockListICDS ON StockListICDS.StockListItemId = StockListItem.StockListItemId
        WHERE StockListItem.StockListItemId = @I_PKId and (ProductRoot.ProductName LIKE '314%' OR ProductRoot.ProductName LIKE '[A-Za-z]%314%') and ProductTypeSTD.ProductTypeName in ( '烧录类' )
        GROUP BY StockListItem.StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                ProductDescription, QtyIssued, MOItem.UOMId, UOMName, WHPerson,StockListICDS.ReceiveNumber,StockList_MO.BoardFace;*/
        RETURN 0;
    END;

    RETURN 0;
END
