/*
DECLARE @I_ReturnMessage NVARCHAR(MAX)=''
EXEC dbo.StockListItemTreeView
    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_FiltCondition = N'' , -- nvarchar(max)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKId = '' , -- char(12)
    @I_ParentPKId = 'STLI000000TC' , -- char(12)
    @I_Parameter = N'' -- nvarchar(100)

SELECT @I_ReturnMessage


*/



-- =============================================
-- Author:		<HUALEI02>
-- Create date: <05 27 2020  9:54AM>
-- Description:	为StockListItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockListItemTreeView]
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
          StockListId CHAR(12)
        );

    INSERT  INTO @TempMOList ( MOID, MOName, StockListId )
            SELECT  DISTINCT
                    a.MOId, RIGHT(b.MOName, 10) MOName, a.StockListId
            FROM    StockList_MO a WITH ( NOLOCK )
            LEFT JOIN dbo.MO b WITH ( NOLOCK ) ON b.MOId = a.MOId
            WHERE   StockListId = @I_ParentPKId;


 --   DECLARE cursor2 CURSOR
 --   FOR
 --   SELECT DISTINCT RIGHT(MOName, 10)
 --   FROM    @TempMOList;
 --   OPEN cursor2; 
 --   FETCH NEXT FROM cursor2 
	--INTO @MOName;
 --   WHILE @@FETCH_STATUS = 0
 --   BEGIN 

 --       EXEC dbo.Sync_SAPMOIssued
 --           @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
 --           @MOName = @MOName  -- varchar(20)
     

 --       FETCH NEXT FROM cursor2 
	--	INTO @MOName;
 --   END;
 --   CLOSE cursor2; 
 --   DEALLOCATE cursor2; 


    IF @I_ParentPKId <> ''
    BEGIN
		
        SELECT TOP 1
                @WorkcenterId = WorkcenterID
        FROM    StockList_MO
        WHERE   StockListId = @I_ParentPKId;

        SELECT  @WorkcenterName = WorkcenterName
        FROM    Workcenter
        WHERE   WorkcenterId = @WorkcenterId;

        IF LEFT(@WorkcenterName, 1) = 'S'
        BEGIN
            SELECT  StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                    ProductDescription, CONVERT (FLOAT, SUM(CASE WHEN ISNULL(MOItem.DeleteFlag, '') = 'X' THEN ISNULL(MOItem.ItemQtyIssued, 0) ELSE MOItem.ItemQtyRequired END)) AS QtyRequired,
                    CONVERT (FLOAT, StockListItem.QtyIssued) AS QtyIssued,
                    CONVERT (FLOAT, SUM(CASE WHEN ISNULL(MOItem.DeleteFlag, '') = 'X' THEN ISNULL(MOItem.ItemQtyIssued, 0) ELSE MOItem.ItemQtyRequired END)) - ISNULL(CONVERT (FLOAT, StockListItem.QtyIssued), 0)
                    AS 未发数, MOItem.UOMId, UOMName, WHPerson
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
            WHERE   StockList_MO.StockListId = @I_ParentPKId AND ( MOItem.ItemQtyRequired > 0 OR MOItem.ItemQtyIssued > 0 ) AND ProductTypeSTD.ProductTypeName IN ( 'A类', '烧录类',
                                                                                                        'AB类' )
            GROUP BY StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                    ProductDescription, QtyIssued, MOItem.UOMId, UOMName, WHPerson

            RETURN 0;
        END;

        SELECT  StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                ProductDescription, CONVERT (FLOAT, SUM(CASE WHEN ISNULL(MOItem.DeleteFlag, '') = 'X' THEN ISNULL(MOItem.ItemQtyIssued, 0) ELSE MOItem.ItemQtyRequired END)) AS QtyRequired,
                CONVERT (FLOAT, StockListItem.QtyIssued) AS QtyIssued,
                CONVERT (FLOAT, SUM(CASE WHEN ISNULL(MOItem.DeleteFlag, '') = 'X' THEN ISNULL(MOItem.ItemQtyIssued, 0) ELSE MOItem.ItemQtyRequired END)) - ISNULL(CONVERT (FLOAT, StockListItem.QtyIssued), 0) AS 未发数,
                MOItem.UOMId, UOMName, WHPerson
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
        WHERE   StockList_MO.StockListId = @I_ParentPKId AND ( MOItem.ItemQtyRequired > 0 OR MOItem.ItemQtyIssued > 0 ) AND ProductTypeSTD.ProductTypeName IN ( 'A类', '烧录类' )
        GROUP BY StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                ProductDescription, QtyIssued, MOItem.UOMId, UOMName, WHPerson;


        RETURN 0;
    END;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
		 
        SELECT  StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                ProductDescription, CONVERT (FLOAT, SUM(CASE WHEN ISNULL(MOItem.DeleteFlag, '') = 'X' THEN ISNULL(MOItem.ItemQtyIssued, 0) ELSE MOItem.ItemQtyRequired END)) AS QtyRequired,
                CONVERT (FLOAT, StockListItem.QtyIssued) AS QtyIssued,
                CONVERT (FLOAT, SUM(CASE WHEN ISNULL(MOItem.DeleteFlag, '') = 'X' THEN ISNULL(MOItem.ItemQtyIssued, 0) ELSE MOItem.ItemQtyRequired END)) - ISNULL(CONVERT (FLOAT, StockListItem.QtyIssued), 0) AS 未发数,
                MOItem.UOMId, UOMName, WHPerson
        FROM    (
                  SELECT DISTINCT
                            MOID, StockListId
                  FROM      @TempMOList
                ) StockList_MO
        INNER JOIN MO WITH ( NOLOCK ) ON MO.MOId = StockList_MO.MOID
        INNER JOIN MOItem WITH ( NOLOCK ) ON MO.MOId = MOItem.MOId AND MOItem.ProductId <> MO.ProductId
        LEFT JOIN StockListItem WITH ( NOLOCK ) ON StockListItem.StockListId = StockList_MO.StockListId AND StockListItem.ProductId = MOItem.ProductId
        INNER JOIN Product WITH ( NOLOCK ) ON MOItem.ProductId = Product.ProductId
        INNER JOIN ProductRoot WITH ( NOLOCK ) ON ProductRoot.ProductRootId = Product.ProductRootId
        LEFT JOIN ProductTypeSTD WITH ( NOLOCK ) ON Product.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
        INNER JOIN UOM WITH ( NOLOCK ) ON MOItem.UOMId = UOM.UOMId
        WHERE   StockListItemId = @I_PKId
        GROUP BY StockListItemId, StockList_MO.StockListId, MOItem.ProductId, ProductTypeName, ProductName,
                ProductDescription, QtyIssued, MOItem.UOMId, UOMName, WHPerson;
        RETURN 0;
    END;

    RETURN 0;
END;






















