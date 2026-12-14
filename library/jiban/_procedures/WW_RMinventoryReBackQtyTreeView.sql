/*




*/

-- =============================================
-- Author:		<andraw>
-- Create date: <07  6 2016  6:25PM>
-- Description:	为_Ls创建导航树视图
-- =============================================
CREATE PROCEDURE dbo.WW_RMinventoryReBackQtyTreeView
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
    DECLARE @Boxsninfo TABLE
        (
          boxsn VARCHAR(50) ,
          cellid VARCHAR(12)
        );
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    BEGIN TRY
	
        CREATE TABLE #agvtaskitem
            (
              AGVDeliverMasterID VARCHAR(12) ,
              OrderNo VARCHAR(50) ,
              AGVTaskInstructItemId VARCHAR(12) ,
              Productid VARCHAR(12) ,
              AgvLoadqty DECIMAL(18, 4) ,
              SplitSentQty DECIMAL(18, 4) ,
              SplitReturnQty DECIMAL(18, 4) ,
              AgvCellQty DECIMAL(18, 4) ,
              Remark VARCHAR(5000) ,
              HandleType INT
            );
        CREATE INDEX idx_Productid ON #agvtaskitem(Productid);
        CREATE INDEX idx_AGVDeliverMasterID ON #agvtaskitem(AGVDeliverMasterID,Remark);

        INSERT  INTO @Boxsninfo ( boxsn )
                SELECT DISTINCT
                        b.BoxSN
                FROM    dbo.AGVDeliverMaster a
                INNER JOIN dbo.AGVDeliverFlow b ON b.OrderNo = a.OrderNo
                WHERE   a.CreateDate >= '2023-02-20' --AND   LEFT(a.OrderNo,3) <> 'LXK' 
                        AND ISNULL(b.HandleType,0) <> 6 AND ISNULL(b.SplitReturnQty, 0) > 0;  
 

        INSERT  INTO #agvtaskitem ( AGVDeliverMasterID, OrderNo, AGVTaskInstructItemId, Productid, AgvLoadqty,
                                    SplitSentQty, SplitReturnQty, AgvCellQty, Remark, HandleType )
                SELECT  a.AGVDeliverMasterID, a.OrderNo, '', b.Productid, SUM(BoxQty), MIN(b.SplitSentQty) SplitSentQty,
                        MAX(IIF(b.HandleType = 6, b.SplitReturnQty, 0)) SplitReturnQty, 0,
                        [Remark] = STUFF((
                                           SELECT   '；' + CONVERT (VARCHAR, BoxSN + '/' + CAST(b2.SplitReturnQty AS NVARCHAR(50)))
                                           FROM     AGVDeliverFlow b2
                                           WHERE    b2.OrderNo = a.OrderNo AND b2.Productid = b.Productid AND b2.IsSplit = 1
                                         FOR
                                           XML PATH('')
                                         ), 1, 1, ''), b.HandleType
                FROM    dbo.AGVDeliverMaster a
                INNER JOIN dbo.AGVDeliverFlow b ON b.OrderNo = a.OrderNo AND b.IsSplit = 1
                WHERE   a.CreateDate >= '2023-02-20'
                GROUP BY a.AGVDeliverMasterID, a.OrderNo, b.Productid, b.HandleType;
 

        DECLARE @Agvproduct TABLE
            (
              Productid VARCHAR(12) ,
              Agvqty DECIMAL(18, 4)
            );
        INSERT  INTO @Agvproduct ( Productid )
                SELECT DISTINCT
                        Productid
                FROM    #agvtaskitem;
     
	 --UPDATE a SET a.Agvqty = b.agvqty FROM @Agvproduct a
	 --  INNER JOIN (SELECT t2.productid,SUM(ISNULL(t2.lotqty,0)) agvqty FROM @Agvproduct t1 
	 --     INNER JOIN dbo.WW_RMInventory t2 WITH(NOLOCK) ON t2.ProductId = t1.Productid AND t2.CellName LIKE '1#2FAGV%'
	 --	  WHERE t2.IsIssueToPickingList = 0  GROUP BY t2.ProductId ) b ON b.ProductId = a.Productid

        SELECT  b.AGVDeliverMasterID, AGVDeliverDetailID,  a.OrderNo, Sort AS 行号, c.HandleType, ProductName, ProductType,
                a.Qty AS '需求数量', a.IssuedQty AS '手工出库数', a.SentQty AS '已发货总数量',
                IIF(a.SentQty + a.IssuedQty - a.Qty > 0 AND LEFT(a.OrderNo, 3) <> 'LXK', a.SentQty + a.IssuedQty - a.Qty, 0) 待回仓数量,
                ISNULL(c.SplitReturnQty, 0) AS '已回仓数量', WHPerson, CASE SortType
                                                                    WHEN 0 THEN '正常'
                                                                    WHEN 2 THEN '取消发料'
                                                                    WHEN 1 THEN '发料完成'
                                                                  END '状态', a.CreateDate, c.Remark,
                CASE WHEN a.Qty > a.SentQty THEN '[RowColor:Y4Z]'
                     WHEN a.SentQty = 0 THEN '[RowColor:YAZ]'
                     WHEN a.Qty <= a.SentQty THEN '[RowColor:YEZ]'
                END ColorControlId
        FROM    AGVDeliverDetail a
        INNER JOIN dbo.AGVDeliverMaster b ON b.AGVDeliverMasterID = a.AGVDeliverMasterID
        INNER JOIN (
                    SELECT  AGVDeliverMasterID, Productid, SUM(AgvLoadqty) AS AgvLoadqty, SUM(SplitSentQty) SplitSentQty,
                            SUM(SplitReturnQty) SplitReturnQty, Remark, HandleType
                    FROM    #agvtaskitem
                    GROUP BY AGVDeliverMasterID, Productid, Remark, HandleType
                  ) c ON c.AGVDeliverMasterID = a.AGVDeliverMasterID AND c.Productid = a.productid
        WHERE   IIF(a.SentQty + a.IssuedQty - a.Qty > 0 AND LEFT(a.OrderNo, 3) <> 'LXK', a.SentQty + a.IssuedQty - a.Qty, 0) > 0 AND a.CreateDate > '2023-02-20' AND ISNULL(c.SplitReturnQty,
                                                                                                        0) = 0 AND ISNULL(c.HandleType,
                                                                                                        0) <> 6;
        RETURN 0;
	 
        DROP TABLE #agvtaskitem;
       
    END TRY
    BEGIN CATCH

        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
    RETURN 0;
END;








--SELECT *FROM dbo.WW_RMInventory WHERE BoxSN ='BGDCK000000009331'














