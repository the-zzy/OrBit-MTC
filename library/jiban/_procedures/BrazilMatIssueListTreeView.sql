
-- =============================================
-- Author:		<1001714>
-- Create date: <01  6 2020  8:07PM>
-- Description:	为BrazilMatIssueList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[BrazilMatIssueListTreeView]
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

    DECLARE @MatIssueNo VARCHAR(50)= '';


    CREATE TABLE #TempNeedPackingList
        (
          Seq INT DEFAULT 0 , --IDENTITY(1, 1) ,
          MOId VARCHAR(20) ,
          CustomerId VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          ItemQtyRequired NUMERIC(18, 4) DEFAULT 0 ,
          MOPackingQty NUMERIC(18, 4) DEFAULT 0, 
		  IsSetting NVARCHAR(20)
        );


    CREATE TABLE #TempHadPickedQty
        (
          MOId VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          MOPackingQty NUMERIC(18, 4)
        );


    CREATE TABLE #TempMODetail
        (
          [MOId] CHAR(12) ,
          [ProductId] CHAR(12) ,
          [CustomerId] CHAR(12) ,
          [ItemQtyRequired] NUMERIC(18, 4)
        );   

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN

        SELECT  b.MOName, p.prdname AS ProductName, SUM(a.ItemQtyRequired) '需求数', SUM(a.MOPackingQty) '已发数',
                c.PackingQty AS '最小包装', c.SafeStockQty AS '安全库存', 0 AS '实扣', 0 AS '最小'
        FROM    #TempNeedPackingList a
        LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
        LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = a.ProductId AND c.CustomerId = a.CustomerId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
        GROUP BY b.MOName, p.prdname, c.PackingQty, c.SafeStockQty; 


        RETURN 0;
    END;

    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        INSERT  INTO #TempMODetail ( MOId, ProductId, CustomerId, ItemQtyRequired )
                SELECT  c.MOId, c.ProductId, a.CustomerId, SUM(c.ItemQtyRequired) ItemQtyRequired
                FROM    dbo.BrazilMatIssue a
                INNER JOIN dbo.BrazilMatIssueItem b ON b.BrazilMatIssueId = a.BrazilMatIssueId
                INNER JOIN dbo.MOItem c ON c.MOId = b.MOId
                WHERE   a.BrazilMatIssueId = @I_ParentPKId AND c.ItemQtyRequired > 0 AND  ISNULL(c.DeleteFlag,'')='' -- 删除Flag是空的 
                GROUP BY c.MOId, c.ProductId, a.CustomerId;	

	-- 需要出库的物料
        INSERT  INTO #TempNeedPackingList ( MOId, ProductId, CustomerId, ItemQtyRequired, MOPackingQty, IsSetting )
                SELECT  a.MOId, a.ProductId, a.CustomerId, SUM(a.ItemQtyRequired) AS ItemQtyRequired, 0 AS MOPackingQty, CASE WHEN b.ProductId IS NULL THEN '未配置' ELSE '已配置' END AS IsSetting
                FROM    #TempMODetail a
                LEFT JOIN dbo.GoodsRule b ( NOLOCK ) ON b.ProductId = a.ProductId AND b.CustomerId = a.CustomerId
                GROUP BY a.MOId, a.ProductId, a.CustomerId, b.ProductId

        SELECT  @MatIssueNo = MatIssueNo
        FROM    dbo.BrazilMatIssue
        WHERE   BrazilMatIssueId = @I_ParentPKId;

        INSERT  INTO #TempHadPickedQty ( MOId, ProductId, MOPackingQty )
                SELECT  b.MOId, b.ProductId, SUM(c.LotQty) AS PickingQty
                FROM    dbo.PickingList a ( NOLOCK )
                INNER JOIN dbo.PickingListItem b ( NOLOCK ) ON b.PickingListId = a.PickingListId
                INNER JOIN dbo.PickingListItemLot c ( NOLOCK ) ON c.PickingListItemId = b.PickingListItemId
                WHERE   a.PickingListName = @MatIssueNo
                GROUP BY b.MOId, b.ProductId;

        UPDATE  a
        SET     a.MOPackingQty = ISNULL(b.MOPackingQty, 0)
        FROM    #TempNeedPackingList a
        INNER JOIN #TempHadPickedQty b ON b.MOId = a.MOId AND b.ProductId = a.ProductId; 

        SELECT   ROW_NUMBER() OVER ( ORDER BY b.MOName ) AS '序号', RIGHT(b.MOName,10) AS MOName, p.prdname AS ProductName, SUM(a.ItemQtyRequired) '需求数', SUM(a.MOPackingQty) '已发数',
                c.PackingQty AS '最小包装', c.SafeStockQty AS '安全库存', 0 AS '实扣', 0 AS '最小', IsSetting '是否配置安全库存'
        FROM    #TempNeedPackingList a
        LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
        LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = a.ProductId AND c.CustomerId = a.CustomerId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
        GROUP BY b.MOName, p.prdname, c.PackingQty, c.SafeStockQty, IsSetting


        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.BrazilMatIssueList INNER JOIN
			--			dbo.WorkflowStep ON dbo.BrazilMatIssueList.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.BrazilMatIssueList.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.BrazilMatIssueList INNER JOIN
			--			  dbo.WorkflowStep ON dbo.BrazilMatIssueList.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.BrazilMatIssueList.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行

    SELECT  b.MOName, p.prdname AS ProductName, SUM(a.ItemQtyRequired) '需求数', SUM(a.MOPackingQty) '已发数',
            c.PackingQty AS '最小包装', c.SafeStockQty AS '安全库存', 0 AS '实扣', 0 AS '最小', IsSetting '是否配置'
    FROM    #TempNeedPackingList a
    LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
    LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = a.ProductId AND c.CustomerId = a.CustomerId
    LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
    GROUP BY b.MOName, p.prdname, c.PackingQty, c.SafeStockQty, IsSetting

    RETURN 0;
END;







