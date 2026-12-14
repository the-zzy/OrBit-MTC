
-- =============================================
-- Author:		<mhy.amtc>
-- Create date: <2018-12-18>
-- Description:	为DeliveryOrderItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryOrderItemTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	DECLARE @totalqty DECIMAL(18,4)=0
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	 SELECT DeliveryOrderItemid,SUM(boxqty) AS startqty,sum(CASE WHEN PointFlat = 1 THEN boxqty ELSE 0 END) AS 已点收数量
	   INTO #tempdelivery  FROM dbo.DeliveryOrderItemlot WHERE DeliveryOrderid = @I_ParentPKId GROUP BY DeliveryOrderItemid
	 CREATE INDEX IXD_ITEMID ON #tempdelivery(DeliveryOrderItemid)


	
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
      
		SELECT    DISTINCT 
		DeliveryOrderItem.DeliveryOrderItemId,
        DeliveryOrderItem.DeliveryOrderId,
        DeliveryOrderItem.LineSequence,
		CASE DeliveryOrderItem.DeliveryOrderItemStatus WHEN '00' THEN  '新建' 
			                              WHEN '10' THEN  '已启动'
										  WHEN '20' THEN '启动完成'
										  WHEN '30' THEN '同步完成' END  AS 状态,
        Product.PrdName as ProductName,
		Product.ProductDescription,
        DeliveryOrderItem.DeliveryQty,
        b.startqty AS 已启动数量,
		DeliveryOrderItem.DeliveryQty - ISNULL(b.startqty,0) AS 未启动数量,
		b.已点收数量,
        d.WorkcenterName AS LGORT,
        DeliveryOrderItem.CustomerOrder,DeliveryOrderItem.CustomerOrderItem AS OrderLine,
		DeliveryOrderItem.DeleteFlag,
        DeliveryOrderItem.ModifyDate
		
	FROM        DeliveryOrderItem WITH(nolock)
	INNER JOIN Product ON DeliveryOrderItem.ProductId = Product.ProductId 
	LEFT JOIN dbo.DeliveryOrderItemlot c ON c.DeliveryOrderItemid = DeliveryOrderItem.DeliveryOrderItemId
	LEFT JOIN dbo.Workcenter d ON c.lgortid = d.WorkcenterId
	LEFT JOIN #tempdelivery AS b 
	   ON(b.DeliveryOrderItemid = DeliveryOrderItem.DeliveryOrderItemid)
	where ISNULL(DeliveryOrderItem.DeleteFlag,'')<>'X' AND DeliveryOrderItem.DeliveryOrderId = @I_ParentPKId
	--order by DeliveryOrderItem.LineSequence

	DROP TABLE #tempdelivery
		return 0
	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT     
		DeliveryOrderItem.DeliveryOrderItemId,
        DeliveryOrderItem.DeliveryOrderId,
        DeliveryOrderItem.LineSequence,
		CASE DeliveryOrderItem.DeliveryOrderItemStatus WHEN '00' THEN  '新建' 
			                              WHEN '10' THEN  '已启动'
										  WHEN '20' THEN '启动完成'
										  WHEN '30' THEN '同步完成' END  AS 状态,
        Product.PrdName as ProductName,
		Product.ProductDescription,
        DeliveryOrderItem.DeliveryQty,
        b.startqty AS 已启动数量,
		DeliveryOrderItem.DeliveryQty - ISNULL(b.startqty,0) AS NostartQty,
		b.已点收数量,
        LGORT,
        DeliveryOrderItem.CustomerOrder,DeliveryOrderItem.CustomerOrderItem AS OrderLine,
		DeliveryOrderItem.DeleteFlag,
        DeliveryOrderItem.ModifyDate
		
	FROM        DeliveryOrderItem
	INNER JOIN Product ON DeliveryOrderItem.ProductId = Product.ProductId 
	LEFT JOIN #tempdelivery AS b 
	   ON(b.DeliveryOrderItemid = DeliveryOrderItem.DeliveryOrderItemid)
	where ISNULL(DeliveryOrderItem.DeleteFlag,'')<>'X' AND DeliveryOrderItem.DeliveryOrderItemId = @I_PKId
	order by DeliveryOrderItem.LineSequence
	DROP TABLE #tempdelivery
		return 0
	end
			
	--向前台返回所有的数据时执行
	SELECT     
		DeliveryOrderItem.DeliveryOrderItemId,
        DeliveryOrderItem.DeliveryOrderId,
        DeliveryOrderItem.LineSequence,
		CASE DeliveryOrderItem.DeliveryOrderItemStatus WHEN '00' THEN  '新建' 
			                              WHEN '10' THEN  '已启动'
										  WHEN '20' THEN '启动完成'
										  WHEN '30' THEN '同步完成' END  AS 状态,
        Product.PrdName as ProductName,
		Product.ProductDescription,
        DeliveryOrderItem.DeliveryQty,
        b.startqty AS 已启动数量,
		DeliveryOrderItem.DeliveryQty - ISNULL(b.startqty,0) AS NostartQty,
		b.已点收数量,
        LGORT,
        DeliveryOrderItem.CustomerOrder,DeliveryOrderItem.CustomerOrderItem AS OrderLine,
		DeliveryOrderItem.DeleteFlag,
        DeliveryOrderItem.ModifyDate
		
	FROM        DeliveryOrderItem
	INNER JOIN Product ON DeliveryOrderItem.ProductId = Product.ProductId 
	LEFT JOIN ( SELECT DeliveryOrderItemid,SUM(boxqty) AS startqty,sum(CASE WHEN PointFlat = 1 THEN boxqty ELSE 0 END) AS 已点收数量
	   FROM dbo.DeliveryOrderItemlot  GROUP BY DeliveryOrderItemid) AS b 
	   ON(b.DeliveryOrderItemid = DeliveryOrderItem.DeliveryOrderItemid)
	where ISNULL(DeliveryOrderItem.DeleteFlag,'')<>'X'
	order by DeliveryOrderItem.LineSequence

	return 0
END
  

  --SELECT * FROM dbo.DeliveryOrderItemlot WHERE PointFlat = 1

  --SELECT * FROM dbo.DeliveryOrder WHERE DeliveryOrderId = 'DLO1000075EP'

  --SELECT DeliveryOrderItemid,SUM(boxqty) AS startqty,sum(CASE WHEN PointFlat = 1 THEN boxqty ELSE 0 END) AS 已点收数量
	 --  FROM dbo.DeliveryOrderItemlot WHERE DeliveryOrderid = 'DLO1000075EP' GROUP BY DeliveryOrderItemid
