-- =============================================
-- Author:		<YF1002>
-- Create date: <10 31 2022  5:46PM>
-- Description:	为AGVDeliverDetail创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVDeliverDetailTreeView]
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
    DECLARE @MateriailIssueNo VARCHAR(30)= '';
    DECLARE @Stocklistid VARCHAR(12)= '';

	--DECLARE @tmpBox TABLE
	--(
	--	BoxSN NVARCHAR(50)
	--)

	--INSERT INTO @tmpBox
	--SELECT DISTINCT a.BoxSN 
	--FROM AGVDeliverFlow a
 --   INNER JOIN dbo.WW_RMInventory b ON b.BoxSN = a.BoxSN

	--    UPDATE  ta
 --   SET     ta.Productid = tb.Productid
 --   FROM    dbo.AGVDeliverFlow ta
 --   INNER JOIN (
 --                SELECT DISTINCT
 --                       a.BoxSN, b.ProductId
 --                FROM   @tmpBox a
 --                INNER JOIN dbo.WW_RMInventory b ON b.BoxSN = a.BoxSN
 --              ) tb ON tb.BoxSN = ta.BoxSN
 --   WHERE   LEFT(ISNULL(ta.Productid, ''), 3) <> 'PRD';

    UPDATE  ta
    SET     ta.Productid = tb.Productid
    FROM    dbo.AGVDeliverFlow ta
    INNER JOIN (
                 SELECT DISTINCT
                        a.BoxSN, b.ProductId
                 FROM   dbo.AGVDeliverFlow a
                 INNER JOIN dbo.WW_RMInventory b ON b.BoxSN = a.BoxSN
               ) tb ON tb.BoxSN = ta.BoxSN
    WHERE   LEFT(ISNULL(ta.Productid, ''), 3) <> 'PRD';





    UPDATE  a
    SET     a.productid = b.DefaultProductId
    FROM    dbo.AGVDeliverDetail a
    INNER JOIN dbo.ProductRoot b ON b.ProductName = a.ProductName
    WHERE   ISNULL(a.productid, '') = '';

    SELECT  @MateriailIssueNo = MaterialIssuanceNO
    FROM    AGVDeliverMaster
    WHERE   AGVDeliverMasterID = @I_ParentPKId;
    DECLARE @Agvproduct TABLE
        (
          Productid VARCHAR(12) ,
          Agvqty DECIMAL(18, 4)
        );

    DECLARE @agvtaskitem TABLE
        (
          AGVDeliverMasterID VARCHAR(12) ,
          OrderNo VARCHAR(50) ,
          AGVTaskInstructItemId VARCHAR(12) ,
          Productid VARCHAR(12) ,
          AgvLoadqty DECIMAL(18, 4) ,
          SplitSentQty DECIMAL(18, 4) ,
          SplitReturnQty DECIMAL(18, 4) ,
          AgvCellQty DECIMAL(18, 4)
        );

    DECLARE @issued TABLE
        (
          Stocklistid VARCHAR(12) ,
          Productid VARCHAR(12) ,
          Issuedqty DECIMAL(18, 4) ,
          AGVDeliverMasterID VARCHAR(12)
        );

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    AGVDeliverDetail
        WHERE   AGVDeliverDetailID = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
 
		
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
    
	
        INSERT  INTO @agvtaskitem ( AGVDeliverMasterID, OrderNo, AGVTaskInstructItemId, Productid, AgvLoadqty,
                                    SplitSentQty, SplitReturnQty, AgvCellQty )
                SELECT  a.AGVDeliverMasterID, a.OrderNo, '', b.Productid, SUM(BoxQty), MIN(b.SplitSentQty) SplitSentQty,
                        MIN(IIF(b.HandleType = 6, b.SplitReturnQty, 0)) SplitReturnQty, 0
                FROM    dbo.AGVDeliverMaster a
                INNER JOIN dbo.AGVDeliverFlow b ON b.OrderNo = a.OrderNo
                WHERE   a.AGVDeliverMasterID = @I_ParentPKId
                GROUP BY a.AGVDeliverMasterID, a.OrderNo, b.Productid;

        INSERT  INTO @Agvproduct ( Productid )
                SELECT DISTINCT
                        Productid
                FROM    @agvtaskitem;
     
        UPDATE  a
        SET     a.Agvqty = b.agvqty
        FROM    @Agvproduct a
        INNER JOIN (
                     SELECT t2.ProductId, SUM(ISNULL(t2.LotQty, 0)) agvqty
                     FROM   @Agvproduct t1
                     INNER JOIN dbo.WW_RMInventory t2 WITH ( NOLOCK ) ON t2.ProductId = t1.Productid AND t2.CellName LIKE '1#2FAGV%'
                     WHERE  t2.IsIssueToPickingList = 0
                     GROUP BY t2.ProductId
                   ) b ON b.ProductId = a.Productid;

        SELECT  AGVDeliverDetailID, a.OrderNo, Sort AS 行号, ProductName, ProductType, a.Qty AS '需求数量',
                a.IssuedQty AS '手工出库数', a.SentQty AS '已发货总数量',
                --IIF(a.SentQty - a.Qty > 0 AND LEFT(a.OrderNo, 2) <> 'LX', a.SentQty - a.Qty, 0) 待回仓数量,
				--IIF(a.SentQty - a.Qty > 0 AND LEFT(a.OrderNo, 3) <> 'LXK', a.SentQty - a.Qty, 0) 待回仓数量,
                IIF(a.SentQty + a.IssuedQty - a.Qty > 0 AND LEFT(a.OrderNo, 3) <> 'LXK', a.SentQty + a.IssuedQty - a.Qty, 0) 待回仓数量,
                c.SplitReturnQty AS '已回仓数量', d.Agvqty AS 'AGV库存数', WHPerson, CASE SortType
                                                                               WHEN 0 THEN '正常'
                                                                               WHEN 2 THEN '取消发料'
                                                                               WHEN 1 THEN '发料完成'
                                                                             END '状态', a.CreateDate,
                CASE WHEN a.Qty > a.SentQty THEN '[RowColor:Y4Z]'
                     WHEN a.SentQty = 0 THEN '[RowColor:YAZ]'
                     WHEN a.Qty <= a.SentQty THEN '[RowColor:YEZ]'
                END ColorControlId
        FROM    AGVDeliverDetail a
        INNER JOIN dbo.AGVDeliverMaster b ON b.AGVDeliverMasterID = a.AGVDeliverMasterID
        left JOIN @Agvproduct d ON d.Productid = a.productid
        LEFT JOIN (
                    SELECT  AGVDeliverMasterID, Productid, SUM(AgvLoadqty) AS AgvLoadqty, SUM(SplitSentQty) SplitSentQty,
                            SUM(SplitReturnQty) SplitReturnQty
                    FROM    @agvtaskitem
                    GROUP BY AGVDeliverMasterID, Productid
                  ) c ON c.AGVDeliverMasterID = a.AGVDeliverMasterID AND c.Productid = a.productid
       WHERE   a.AGVDeliverMasterID = @I_ParentPKId;
  --      WHERE   IIF(a.SentQty + a.IssuedQty - a.Qty > 0  , a.SentQty + a.IssuedQty - a.Qty, 0) > 0 AND 
		--ISNULL(c.SplitReturnQty,0) = 0 AND a.CreateDate > '2023-02-01'; 
        RETURN 0;
    END;
			
			--向前台返回所有的数据时执行
    SELECT  *
    FROM    AGVDeliverDetail;
    RETURN 0;
END;



--SELECT *FROM dbo.AGVDeliverMaster WHERE OrderNo ='STL22120200001_001'









