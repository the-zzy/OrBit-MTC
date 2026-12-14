
-- =============================================
-- Author:		<1001714>
-- Create date: <01  6 2020  8:07PM>
-- Description:	为BrazilMatIssueList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE   PROCEDURE [dbo].[BrazilMatIssueSumListTreeView]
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
        ( BrazilMatIssueid CHAR(12),
          Seq INT DEFAULT 0 , --IDENTITY(1, 1) ,
          MOId VARCHAR(20) ,
          CustomerId VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          ItemQtyRequired NUMERIC(18, 4) DEFAULT 0 ,
          MOPackingQty NUMERIC(18, 4) DEFAULT 0 ,
          MoveQty NUMERIC(18, 4) DEFAULT 0 ,
          IsSetting NVARCHAR(20),
		  palletqty DECIMAL(18,4) DEFAULT 0
        );


    CREATE TABLE #TempHadPickedQty
        ( BrazilMatIssueid CHAR(12),
          MOId VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          PickingListStates VARCHAR(20) ,
          MOPackingQty NUMERIC(18, 4) ,
          MoveQty NUMERIC(18, 4)
        );


    CREATE TABLE #TempMODetail
        ( BrazilMatIssueid CHAR(12),
          [MOId] CHAR(12) ,
          [ProductId] CHAR(12) ,
          [CustomerId] CHAR(12) ,
          [ItemQtyRequired] NUMERIC(18, 4)
        );   

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN

        SELECT  p.prdname AS ProductName, SUM(a.ItemQtyRequired) '需求数', SUM(a.MOPackingQty) '已发数',
                c.PackingQty AS '最小包装', c.SafeStockQty AS '安全库存', 0 AS '实扣', 0 AS '最小'
        FROM    #TempNeedPackingList a
        LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
        LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = a.ProductId AND c.CustomerId = a.CustomerId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
        GROUP BY p.prdname, c.PackingQty, c.SafeStockQty; 


        RETURN 0;
    END;

    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        INSERT  INTO #TempMODetail (BrazilMatIssueid, MOId, ProductId, CustomerId, ItemQtyRequired )
                SELECT a.BrazilMatIssueId, c.MOId, c.ProductId, a.CustomerId, SUM(c.ItemQtyRequired) ItemQtyRequired
                FROM    dbo.BrazilMatIssue a
                INNER JOIN dbo.BrazilMatIssueItem b ON b.BrazilMatIssueId = a.BrazilMatIssueId
                INNER JOIN dbo.MOItem c ON c.MOId = b.MOId
                WHERE   a.BrazilMatIssueId = @I_ParentPKId AND c.ItemQtyRequired > 0 AND ISNULL(c.DeleteFlag, '') = '' -- 删除Flag是空的 
                GROUP BY  a.BrazilMatIssueId,c.MOId, c.ProductId, a.CustomerId;	

	---装箱入栈数量
	    SELECT ProductID,SUM(lotqty) AS PalletQty INTO #palleting FROM dbo.CKDPacking WITH(NOLOCK)WHERE BrazilMatIssuedId = @I_ParentPKId
		   GROUP BY ProductID

	-- 需要出库的物料
        INSERT  INTO #TempNeedPackingList (BrazilMatIssueid, MOId, ProductId, CustomerId, ItemQtyRequired, MOPackingQty, IsSetting )
                SELECT  a.BrazilMatIssueid,a.MOId, a.ProductId, a.CustomerId, SUM(a.ItemQtyRequired) AS ItemQtyRequired, 0 AS MOPackingQty,
                        CASE WHEN b.ProductId IS NULL THEN '未配置'
                             ELSE '已配置'
                        END AS IsSetting
                FROM    #TempMODetail a
                LEFT JOIN dbo.GoodsRule b ( NOLOCK ) ON b.ProductId = a.ProductId AND b.CustomerId = a.CustomerId
                GROUP BY a.BrazilMatIssueid, a.MOId, a.ProductId, a.CustomerId, b.ProductId;

        SELECT  @MatIssueNo = MatIssueNo
        FROM    dbo.BrazilMatIssue
        WHERE   BrazilMatIssueId = @I_ParentPKId;

        INSERT  INTO #TempHadPickedQty ( BrazilMatIssueid,MOId, ProductId, PickingListStates, MOPackingQty, MoveQty )
                SELECT @I_ParentPKId, b.MOId, b.ProductId, PickingListStates, SUM(c.LotQty) AS PickingQty, SUM(c.LotQty) AS MoveQty
                FROM    dbo.PickingList a ( NOLOCK )
                INNER JOIN dbo.PickingListItem b ( NOLOCK ) ON b.PickingListId = a.PickingListId
                INNER JOIN dbo.PickingListItemLot c ( NOLOCK ) ON c.PickingListItemId = b.PickingListItemId
                WHERE   a.PickingListName = @MatIssueNo
                GROUP BY b.MOId, b.ProductId, a.PickingListStates;


		-- 已扫描数
        UPDATE  a
        SET     a.MOPackingQty = ISNULL(b.MOPackingQty, 0)
        FROM    #TempNeedPackingList a
        INNER JOIN (
                     SELECT MOId, ProductId, SUM(MOPackingQty) AS MOPackingQty
                     FROM   #TempHadPickedQty
                     GROUP BY MOId, ProductId
                   ) b ON b.MOId = a.MOId AND b.ProductId = a.ProductId; 
		
		-- 已调拨数
        UPDATE  a
        SET     a.MoveQty = b.MoveQty
        FROM    #TempNeedPackingList a
        INNER JOIN (
                     SELECT MOId, ProductId, SUM(MoveQty) AS MoveQty
                     FROM   #TempHadPickedQty
                     WHERE  PickingListStates IN ( '20', '30' )
                     GROUP BY MOId, ProductId
                   ) b ON b.MOId = a.MOId AND b.ProductId = a.ProductId;

	DECLARE @Disptable TABLE(productid VARCHAR(30),Rownum INT,ProductName VARCHAR(40),ProductTypeName NVARCHAR(10),
	    ItemQtyRequired DECIMAL(18,4),MOPackingQty DECIMAL(18,4),SapMoveQty DECIMAL(18,4),PalletQty DECIMAL(18,4),
		PackingQty DECIMAL(18,4),SafeStockQty DECIMAL(18,4),DisCount DECIMAL(18,4),MinSize DECIMAL(18,4),IsSetting VARCHAR(20))

	INSERT INTO @Disptable
	        ( productid,Rownum,ProductName,ProductTypeName,ItemQtyRequired,MOPackingQty,SapMoveQty,PalletQty,
			PackingQty,SafeStockQty,DisCount,MinSize,IsSetting     )
        SELECT  RTRIM(BrazilMatIssueid)+RTRIM(p.ProductId) AS productid,ROW_NUMBER() OVER ( ORDER BY p.prdname ) AS Rownum,
		        p.prdname AS ProductName,k.ProductTypeName, SUM(a.ItemQtyRequired) ItemQtyRequired,
                SUM(a.MOPackingQty) AS MOPackingQty, SUM(a.MoveQty) AS SapMoveQty,ISNULL(q.PalletQty,0) AS PalletQty, c.PackingQty AS PackingQty,
                c.SafeStockQty  , 0 AS DisCount, 0 AS MinSize, IsSetting 
        FROM    #TempNeedPackingList a
        LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
        LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = a.ProductId AND c.CustomerId = a.CustomerId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
		LEFT JOIN dbo.ProductTypeSTD  k ON k.ProductTypeSTDID = p.ProductTypeSTDID 
		LEFT JOIN #palleting q  ON q.ProductID = a.ProductId
        GROUP BY a.BrazilMatIssueid,p.ProductId,p.prdname,k.ProductTypeName, c.PackingQty, c.SafeStockQty, IsSetting,q.PalletQty


		SELECT productid,Rownum,ProductName,ProductTypeName,
		  CASE  WHEN (ItemQtyRequired <= ISNULL(PalletQty,0) AND ProductTypeName ='C类') THEN 'PASS' 
				WHEN (ItemQtyRequired = ISNULL(PalletQty,0) AND ProductTypeName IN('A类','B类','AB类')) THEN 'PASS' 
		        WHEN (ItemQtyRequired < ISNULL(PalletQty,0) AND ProductTypeName IN('A类','B类','AB类')) THEN 'NG'
		        WHEN ItemQtyRequired > ISNULL(PalletQty,0)   THEN 'NG'
		  END AS '包装状态',
		ItemQtyRequired,MOPackingQty AS '已扫描数' ,
		SapMoveQty,PalletQty AS '装栈包装数量',PackingQty,SafeStockQty,DisCount '实扣',MinSize AS '最小',IsSetting,
		 case WHEN ItemQtyRequired > ISNULL(PalletQty,0)     then  '[RowColor:Y4Z]' 
		      when (ItemQtyRequired < ISNULL(PalletQty,0) AND ProductTypeName IN('A类','B类','AB类')) then  '[RowColor:YAZ]' 		    
		      WHEN (ItemQtyRequired <= ISNULL(PalletQty,0) AND ProductTypeName ='C类')  then  '[RowColor:YEZ]' 			
			  WHEN (ItemQtyRequired = ISNULL(PalletQty,0) AND ProductTypeName IN('A类','B类','AB类'))  then  '[RowColor:YEZ]'   
			end   ColorControlId  
			 
		
		 FROM @Disptable



		--DROP TABLE #palleting
		--DROP TABLE #TempHadPickedQty
		--DROP TABLE #TempMODetail
		--DROP TABLE #TempNeedPackingList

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

    SELECT  RTRIM(a.BrazilMatIssueid) + RTRIM(p.ProductId) AS productid ,p.prdname AS ProductName, SUM(a.ItemQtyRequired) '需求数', SUM(a.MOPackingQty) '已发数', c.PackingQty AS '最小包装',
            c.SafeStockQty AS '安全库存', 0 AS '实扣', 0 AS '最小', IsSetting '是否配置'
    FROM    #TempNeedPackingList a
    LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
    LEFT JOIN dbo.GoodsRule c ( NOLOCK ) ON c.ProductId = a.ProductId AND c.CustomerId = a.CustomerId
    LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
    GROUP BY  a.BrazilMatIssueid,p.ProductId,p.prdname, c.PackingQty, c.SafeStockQty, IsSetting;

    RETURN 0;
END;










