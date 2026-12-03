
-- =============================================
-- Author:		<bill>
-- Create date: <03 22 2012  5:48PM>
-- Description:	为PickingListItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BrazilMatPickingListItemLotTreeView]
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
	

	--select @I_ParentPKId as aa, @I_PKId as bb
	--return 0

	--SELECT @I_PlugInCommand AS b,@I_ParentPKId AS a
	--RETURN 0
	
    IF @I_PlugInCommand = 'BMIS'
    BEGIN
        DECLARE @bizrname VARCHAR(30)= '';
        DECLARE @pickinglistid VARCHAR(12)= '';
	   

        SELECT  @bizrname = MatIssueNo
        FROM    dbo.BrazilMatIssue
        WHERE   BrazilMatIssueId = @I_ParentPKId; 
        SELECT  PickingListId, PickingListName, PickingListSeq, PickingListDescription
        INTO    #TempPickList
        FROM    dbo.PickingList WITH ( NOLOCK )
        WHERE   PickingListName = @bizrname;

	   --SELECT @bizrname AS a,@I_ParentPKId AS b
	   --RETURN 0

        SELECT a.PickingListName, a.PickingListDescription, b.LotSN, c.ProductName, d.ProductDescription,
                SUM(b.LotQty) AS '领料数量', SUM(b.UsedQty) AS '已包装数量'
        FROM    #TempPickList a
        INNER JOIN PickingListItem g ON ( g.PickingListId = a.PickingListId )
        INNER JOIN PickingListItemLot b ON ( b.PickingListItemId = g.PickingListItemId )
        INNER JOIN ProductRoot c ON ( c.DefaultProductId = b.ProductId )
        INNER JOIN Product d ON ( d.ProductId = b.ProductId )
        GROUP BY a.PickingListName, a.PickingListDescription, b.LotSN, c.ProductName, d.ProductDescription;  		
        RETURN 0;
    END;
    ELSE
    BEGIN
        IF @I_ParentPKId <> ''
        BEGIN
	   -- select top 100 * from PickingListItemLot where createdate >= '2018-03-13'
            SELECT  b.PickingListItemLotId, a.PickingListName, a.PickingListDescription, b.LotSN, c.ProductName,
                    d.ProductDescription, b.LotQty AS '领料数量', b.Operatorname
            FROM    PickingList a
            INNER JOIN PickingListItem g ON ( g.PickingListId = a.PickingListId )
            INNER JOIN PickingListItemLot b ON ( b.PickingListItemId = g.PickingListItemId )
            INNER JOIN ProductRoot c ON ( c.DefaultProductId = b.ProductId )
            INNER JOIN Product d ON ( d.ProductId = b.ProductId )
            WHERE   g.PickingListItemId = @I_ParentPKId;
            RETURN 0;
        END;
	
	
	
        IF @I_PKId <> ''
        BEGIN
            SELECT  b.PickingListItemLotId, a.PickingListName, a.PickingListDescription, b.LotSN, c.ProductName,
                    d.ProductDescription, b.LotQty AS '领料数量', b.Operatorname
            FROM    PickingList a
            INNER JOIN PickingListItem g ON ( g.PickingListId = a.PickingListId )
            INNER JOIN PickingListItemLot b ON ( b.PickingListItemId = g.PickingListItemId )
            INNER JOIN ProductRoot c ON ( c.DefaultProductId = b.ProductId )
            INNER JOIN Product d ON ( d.ProductId = b.ProductId )
            WHERE   g.PickingListId = @I_PKId;
		--return 0

            RETURN 0;
        END;
	
        SELECT  PickingListItemLot.PickingListItemLotId, PickingListItemLot.PickingListItemId, PickingListItemLot.LotId,
                PickingListItemLot.LotSN, PickingListItemLot.LotQty AS '领料数量', PickingListItemLot.StockOutName,
                SysUser.UserName AS StockOutUserName, PickingListItemLot.StockOutDatetime,
                SpecificationRoot.SpecificationName, PickingListItemLot.CreateDate
        FROM    Specification
        INNER JOIN Lot ON Specification.SpecificationId = Lot.SpecificationId
        INNER JOIN SpecificationRoot ON Specification.SpecificationRootId = SpecificationRoot.SpecificationRootId
        RIGHT OUTER JOIN PickingListItemLot ON Lot.LotId = PickingListItemLot.LotId
        LEFT OUTER JOIN SysUser ON PickingListItemLot.StockOutUserId = SysUser.UserId;
		
        RETURN 0;
    END;
		
END;


