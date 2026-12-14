

/*

EXEC dbo.FeedBackItemTreeView
    @I_ReturnMessage = N'' , -- nvarchar(max)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_FiltCondition = N'' , -- nvarchar(max)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKId = '' , -- char(12)
    @I_ParentPKId = 'FDBK000000W5' , -- char(12)
    @I_Parameter = N'' -- nvarchar(100)


*/

-- =============================================
-- Author:		<1001714>
-- Create date: <06 22 2021 10:34AM>
-- Description:	为FeedBackItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FeedBackItemTreeView]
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

    --IF NOT EXISTS ( SELECT  *
    --                FROM    dbo.FeedBackItem
    --                WHERE   FeedBackId = @I_ParentPKId )
    --BEGIN 
	
    --    DECLARE @RowCount INT= 0;


    --    DECLARE @TempFeedBackItem TABLE
    --        (
    --          Seq INT IDENTITY(1, 1) ,
    --          MIDOC_NUM NVARCHAR(30) ,
    --          MIDOC_ROW VARCHAR(20) ,
    --          VNDOC_NUM VARCHAR(30) ,
    --          VNDOC_ROW VARCHAR(20) ,
    --          MATERIAL1 VARCHAR(30) ,
    --          MAT_DESC1 NVARCHAR(200) ,
    --          QUANTITY1 INT  ,
    --          MI_PROJ1 NVARCHAR(20) ,
    --          MATERIAL2 VARCHAR(30) ,
    --          MAT_DESC2 NVARCHAR(200) ,
    --          QUANTITY2 INT  ,
    --          WARE_TYPE VARCHAR(20) ,
    --          GOOD_BAD VARCHAR(20) ,
    --          WO_CONSUM VARCHAR(20) ,
    --          COMM_ITM NVARCHAR(100) ,
    --          EXT_QUAN NVARCHAR(100) ,
    --          BOMQtyRequired NUMERIC(18, 4)
    --        );

   
    --    DECLARE @TempFeedBackItemId TABLE
    --        (
    --          Seq INT ,
    --          FeedBackItemId CHAR(12)
    --        );

    --    INSERT  INTO @TempFeedBackItem ( MIDOC_NUM, MIDOC_ROW, VNDOC_NUM, VNDOC_ROW, MATERIAL1, MAT_DESC1, QUANTITY1,
    --                                     MI_PROJ1, MATERIAL2, MAT_DESC2, QUANTITY2, WARE_TYPE, GOOD_BAD, WO_CONSUM,
    --                                     COMM_ITM, EXT_QUAN, BOMQtyRequired )
    --            SELECT  '', '', a.MOName, MAX(b.LineSequence) AS Line, e.Vendor_ProductKey, e.Vendor_ProductDesc,
    --                    CAST(SUM(b.ItemQtyRequired) AS INT), CASE WHEN ISNULL(a.CustomerPN, '') = '' THEN '没设定产小米料号'
    --                                                              ELSE a.CustomerPN
    --                                                         END,
    --                    CASE WHEN ISNULL(a.DIPProductKey, '') = '' THEN '没设定产小米料号'
    --                         ELSE a.DIPProductKey
    --                    END, c.ProductDescription, CAST(SUM(a.FeedBackQty) AS INT),
    --                    CASE WHEN LEFT(a.SOName, 3) = '203' THEN 'TP'
    --                         ELSE 'MP'
    --                    END, 'GM', 'N', a.SOName, '', b.BOMQtyRequired
    --            FROM    dbo.FeedBack a WITH ( NOLOCK )
    --            INNER JOIN MOItem b WITH ( NOLOCK ) ON b.MOId = a.MOId AND b.ItemQtyRequired > 0 AND b.BOMQtyRequired > 0 AND b.LineSequence <> '0000' AND DeleteFlag = ''
    --            INNER JOIN Product c WITH ( NOLOCK ) ON c.ProductId = b.ProductId AND LEFT(c.prdname, 1) = 'K'
    --            INNER JOIN MIPOProduct e ON e.ProductId = b.ProductId AND ISNULL(MiShortNum, '') = ''
    --            WHERE   a.FeedBackId = @I_ParentPKId
    --            GROUP BY a.MOName, e.Vendor_ProductKey, e.Vendor_ProductDesc, a.CustomerPN, a.ProductName,
    --                    a.DIPProductKey, c.ProductDescription, a.SOName, b.BOMQtyRequired;


    --    SELECT  @RowCount = COUNT(*)
    --    FROM    @TempFeedBackItem;


    --    INSERT  INTO @TempFeedBackItemId ( Seq, FeedBackItemId )
    --            EXEC dbo.SysGetObjectPKIdBatch
    --                @ObjectId = '' , -- char(12)
    --                @ObjectName = N'FeedBackItem' , -- nvarchar(100)
    --                @RowCount = @RowCount;	


    --    INSERT  INTO dbo.FeedBackItem ( FeedBackItemId, FeedBackId, MIDOC_NUM, MIDOC_ROW, VNDOC_NUM, VNDOC_ROW,
    --                                    MATERIAL1, MAT_DESC1, QUANTITY1, MI_PROJ1, MATERIAL2, MAT_DESC2, QUANTITY2,
    --                                    WARE_TYPE, GOOD_BAD, WO_CONSUM, COMM_ITM, EXT_QUAN, BOMQty, ERPIssuedQty,
    --                                    CreateDate )
    --            SELECT  b.FeedBackItemId, @I_ParentPKId, a.MIDOC_NUM, a.MIDOC_ROW, a.VNDOC_NUM, a.VNDOC_ROW, a.MATERIAL1,
    --                    a.MAT_DESC1, a.QUANTITY1, a.MI_PROJ1, a.MATERIAL2, a.MAT_DESC2, a.QUANTITY2, a.WARE_TYPE,
    --                    a.GOOD_BAD, a.WO_CONSUM, a.COMM_ITM, a.EXT_QUAN, 0, 0, GETDATE()
    --            FROM    @TempFeedBackItem a
    --            INNER JOIN @TempFeedBackItemId b ON b.Seq = a.Seq;

    --END; 


    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    FeedBackItem
        WHERE   FeedBackItemId = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.FeedBackItem INNER JOIN
			--			dbo.WorkflowStep ON dbo.FeedBackItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.FeedBackItem.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.FeedBackItem INNER JOIN
			--			  dbo.WorkflowStep ON dbo.FeedBackItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.FeedBackItem.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			

			

			--向前台返回所有的数据时执行
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN

        DECLARE @TempTitle TABLE
            (
              id INT IDENTITY(1, 1) ,
              FeedBackItemId VARCHAR(20) ,
              BatchRowId VARCHAR(10) ,
              MOName VARCHAR(20) ,
              RouteType VARCHAR(10) ,
              MOQtyRequired VARCHAR(50) ,
              SMTProductName VARCHAR(50) ,
              DIPProductName VARCHAR(50) ,
              MIDOC_NUM NVARCHAR(30) ,
              MIDOC_ROW VARCHAR(20) ,
              VNDOC_NUM VARCHAR(30) ,
              VNDOC_ROW VARCHAR(20) ,
              ProductName VARCHAR(30) ,
              MATERIAL1 VARCHAR(30) ,
              MAT_DESC1 NVARCHAR(200) ,
              QUANTITY1 VARCHAR(20) ,
              ERPIssuedQty VARCHAR(50) ,
              DiffQty NVARCHAR(20) ,
              MI_PROJ1 NVARCHAR(20) ,
              MATERIAL2 VARCHAR(30) ,
              MAT_DESC2 NVARCHAR(200) ,
              QUANTITY2 VARCHAR(20) ,
              WARE_TYPE VARCHAR(20) ,
              GOOD_BAD VARCHAR(20) ,
              WO_CONSUM VARCHAR(20) ,
              COMM_ITM NVARCHAR(100) ,
              EXT_QUAN NVARCHAR(100)
            );

        INSERT  INTO @TempTitle ( FeedBackItemId, BatchRowId, MOName, MOQtyRequired, RouteType, SMTProductName,
                                  DIPProductName, MIDOC_NUM, MIDOC_ROW, VNDOC_NUM, VNDOC_ROW, ProductName, MATERIAL1,
                                  MAT_DESC1, QUANTITY1, ERPIssuedQty, DiffQty, MI_PROJ1, MATERIAL2, MAT_DESC2, QUANTITY2,
                                  WARE_TYPE, GOOD_BAD, WO_CONSUM, COMM_ITM, EXT_QUAN )
        VALUES  ( @I_PKId, '000000', '工单号', '工单数量', '类别', 'SMT料号', 'DIP料号', '小米业务单据号', '单据行号', '代工厂工单号', '代工厂单据行号',
                  '兆驰料号', '小米组件料号', '描述', '耗用数量', 'SAP发料数', '需求-发料', '项目', '小米产品料号', '描述', '产出数量', '试产/量产', '良品/不良品',
                  '是否工单超耗', '备注', 'Col: EXT_QUAN' );

        SELECT  @I_PKId AS FeedBackItemId, BatchRowId, MOName, MOQtyRequired, RouteType, SMTProductName, DIPProductName,
                MIDOC_NUM, MIDOC_ROW, VNDOC_NUM, VNDOC_ROW,ProductName, MATERIAL1, MAT_DESC1, QUANTITY1, ERPIssuedQty, DiffQty,
                MI_PROJ1, MATERIAL2, MAT_DESC2, QUANTITY2, WARE_TYPE, GOOD_BAD, WO_CONSUM, COMM_ITM, EXT_QUAN
        FROM    @TempTitle
        UNION ALL
        SELECT  FeedBackItemId AS FeedBackItemId, BatchRow AS BatchRowId, MOName, CAST(MOQtyRequired AS VARCHAR(30)),
                RouteType, SMTProductName, DIPProductName, MIDOC_NUM, MIDOC_ROW, VNDOC_NUM, VNDOC_ROW,p.prdname AS ProductName, MATERIAL1,
                MAT_DESC1, CAST(QUANTITY1 AS VARCHAR(30)), CAST(ERPIssuedQty AS VARCHAR(30)),
                CAST(QUANTITY1 - ERPIssuedQty AS VARCHAR(50)) AS DiffQty, MI_PROJ1, MATERIAL2, MAT_DESC2,
                CAST(QUANTITY2 AS VARCHAR(30)), WARE_TYPE, GOOD_BAD, WO_CONSUM, COMM_ITM, EXT_QUAN
        FROM    FeedBackItem A ( NOLOCK )
        LEFT JOIN dbo.Product P ON P.ProductId = A.ProductId
        WHERE   FeedBackId = @I_ParentPKId
        ORDER BY BatchRowId ASC;
		
		
		 
        RETURN 0;
    END;

    RETURN 0;
END;





