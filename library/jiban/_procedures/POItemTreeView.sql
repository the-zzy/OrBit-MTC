
-- =============================================
-- Author:		<administrator>
-- Create date: <07 23 2009  1:01PM>
-- Description:	为POItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[POItemTreeView]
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

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
		declare @PageMode char(1) --翻页模式 0-首次执行,1-下翻一页,2-上翻一页,3-刷新当前页,4-针对子导航树的处理，5-末页
		declare @TopId char(12)   --由前台返回的首行PKID
		declare @EndId char(12)   --由前台反回的末行PKID

		set @PageMode=substring(@I_FiltCondition,1,1)
		set @TopId=substring(@I_FiltCondition,2,12)
		set @EndId=substring(@I_FiltCondition,14,12)


		--DECLARE @Postring VARCHAR(MAX)
		--SELECT   @Postring = RTRIM(@Postring) + CASE WHEN ISNULL(@Postring,'') ='' THEN + '' + RTRIM(Poname) ELSE +''''',''''' + RTRIM(PoName) end  FROM po WHERE poid = @I_ParentPKId
  --      EXEC dbo.ADC_SyncSrmPoidBatch
	 --      @ReturnMessage=N'', -- nvarchar(max)
  --         @PoString=  @PoString-- nvarchar(max)


	 --UPDATE  dbo.VendorDeliveryItem SET ItemQtyRejected = ItemQtyDelivery - ISNULL(ItemQtyReceived,0)
		--  WHERE POId = @I_PKId AND VendorDeliveryItemStatus = '40' AND ISNULL(ItemQtyRejected,0)=0
			   
		--UPDATE poitem SET ItemStartQty = 0 WHERE poid = @I_ParentPKId
  --      UPDATE a SET a.ItemStartQty = b.startqty FROM poitem a
		--    INNER JOIN (SELECT poitemid,SUM(ItemQtyDelivery - ISNULL(ItemQtyRejected,0)) startqty  FROM dbo.VendorDeliveryItem 
		--	 WITH(NOLOCK) WHERE poid = @I_ParentPKId AND DeleteFlag IN('','0') GROUP BY poitemid) b ON b.poitemid = a.poitemid
	
	

	if @I_ParentPKId<>''
	begin
		SELECT     
			POItem.POItemId, 
			POItem.POId, 
			RTRIM(dbo.NoSrmpo.confirm) AS 排期,
			POItem.ItemSequence as ItemSequence, 
			POItem.ProductId, 
			nosrmpo.flag AS 活动,
			Product.PrdName as ProductName, 
			--UOM.UOMName AS PurchaseUOM, 
			Convert(float,POItem.ItemQtyRequired) as ItemQtyRequired, 
			Convert(float,(POItem.ItemQtyRequired  - poitem.ItemStartQty)) AS NStartedQty,		
			Convert(float,POItem.ItemQtyReceived) as ItemQtyReceived, 
			Convert(float,POItem.ItemQtyRejected) as ItemQtyRejected, 
			Poitem.SrmNoCompqty AS 'SRM可制单',
			POItem.POItemStatus,
			Product.ProductDescription
		FROM  POItem 
		LEFT  JOIN Product ON Product.ProductId = POItem.ProductId 
		--RIGHT JOIN UOM ON UOM.UOMId = Product.PurchaseUOMId 
		LEFT JOIN dbo.NoSrmpo ON(NoSrmpo.poitemid = POItem.POitemId)
		--left join( select sum(itemqtyrejected) as rejectedqty,poitemid from  VendorDeliveryItem where poid =  @I_ParentPKId 
		--   group by poitemid) as t3  on (t3.poitemid = POItem.POItemId)

		where POItem.POId=@I_ParentPKId and ISNULL(poitem.DeleteFlag,'') IN('0','') 
		--order by POItem.ItemSequence

		return 0
	end

	if @I_PKId<>''
	begin
		SELECT     
			POItem.POItemId, 
			POItem.POId, 
			POItem.ItemSequence as ItemSequence, 
			POItem.ProductId, 
			Product.PrdName as ProductName, 
			UOM.UOMName AS PurchaseUOM, 
			Convert(float,POItem.ItemQtyRequired) as ItemQtyRequired, 
			Convert(float,POItem.ItemQtyRequired - poitem.ItemStartQty) + CONVERT(float,RejectedQty)  AS NStartedQty,		
			Convert(float,ISNULL(POItem.ItemQtyReceived,0)) as ItemQtyReceived, 
			Convert(float,ISNULL(RejectedQty,0)) as ItemQtyRejected,
			POItem.POItemStatus,Product.ProductDescription

		FROM  POItem 
		LEFT JOIN Product ON Product.ProductId = POItem.ProductId 
		LEFT  JOIN UOM ON UOM.UOMId = Product.PurchaseUOMId 
	---	LEFT JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
		LEFT JOIN (select  sum(case when a.IsSpare=0  then a.lotqty else 0 end)  AS StartedQty,
                            sum(case when a.IsSpare=1  then a.lotqty else 0 end)  AS SpareQty, 
		                    ---sum(distinct b.ItemQtyRejected) as RejectedQty,
		                     a.poitemid    
         from VendorDeliveryItemLot a where  a.poid = @I_ParentPKId and a.iscancel = 0 group by a.poitemid) as t2 on(t2.poitemid = poitem.poitemid)
		left join( select sum(itemqtyrejected) as rejectedqty,poitemid from  VendorDeliveryItem where poid =  @I_ParentPKId 
		   group by poitemid) as t3  on (t3.poitemid = POItem.POItemId)

		where POItem.POItemId=@I_PKId and ISNULL(poitem.DeleteFlag,'') IN('0','') 
		order by POItem.ItemSequence

		return 0
	end
	 -- 第一页
	if @PageMode='0'
	begin  

	   SELECT    top 1000
	    po.POId,  
		POItem.POItemId, 
		POItem.ItemSequence as ItemSequence, 
		POItem.ProductId, 
		Product.PrdName as ProductName, 
		Product.ProductDescription, 
		UOM.UOMName AS PurchaseUOM, 
		POItem.ItemQtyRequired, 
		POItem.ItemQtyReceived, 
		POItem.ItemQtyRejected, 
		POItem.DateRequired,
		POItem.POItemStatus
	  FROM  po 	
	  inner join POItem on(poitem.poid = po.poid) 
	  RIGHT OUTER JOIN uom     ON UOM.UOMId = POItem.PurchaseUOMId 
	  RIGHT OUTER JOIN Product ON Product.ProductId = POItem.ProductId 	
	  --LEFT OUTER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
	  where  isnull(poitem.poitemid,'') <> '' and itemqtyrequired + itemqtyrejected - itemqtyreceived > 0  and postatus = '已审批' 
	  order by POItem.ItemSequence 
	return 0
	end
	-- 下一页
	if @PageMode='1'
	begin  

	   SELECT    top 1000 
		PO.POId, 
		POItem.POItemId, 
		POItem.ItemSequence as ItemSequence, 
		POItem.ProductId, 
		Product.prdName as ProductName, 
		Product.ProductDescription, 
		UOM.UOMName AS PurchaseUOM, 
		POItem.ItemQtyRequired, 
		POItem.ItemQtyReceived, 
		POItem.ItemQtyRejected, 
		POItem.DateRequired,
		POItem.POItemStatus
	  FROM  po 	
	  inner join POItem on(poitem.poid = po.poid) 
	  RIGHT OUTER JOIN uom     ON UOM.UOMId = POItem.PurchaseUOMId 
	  RIGHT OUTER JOIN Product ON Product.ProductId = POItem.ProductId 	
	  --LEFT OUTER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
	  where po.poid > @endid and  isnull(poitem.poitemid,'') <> '' and itemqtyrequired + itemqtyrejected - itemqtyreceived > 0  and postatus = '已审批' 
	  order by POItem.ItemSequence 
	return 0
	end

	--上一页
	if @PageMode='2'
	begin  
	  select * from (
	   SELECT    top 1000 
		PO.POId, 
		POItem.POItemId, 
		POItem.ItemSequence as ItemSequence, 
		POItem.ProductId, 
		Product.PrdName as ProductName, 
		Product.ProductDescription, 
		UOM.UOMName AS PurchaseUOM, 
		POItem.ItemQtyRequired, 
		POItem.ItemQtyReceived, 
		POItem.ItemQtyRejected, 
		POItem.DateRequired,
		POItem.POItemStatus
	  FROM  po 	
	  inner join POItem on(poitem.poid = po.poid) 
	  RIGHT OUTER JOIN uom     ON UOM.UOMId = POItem.PurchaseUOMId 
	  RIGHT OUTER JOIN Product ON Product.ProductId = POItem.ProductId 	
	  --LEFT OUTER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
	  where po.poid > @endid and  isnull(poitem.poitemid,'') <> '' and itemqtyrequired + itemqtyrejected - itemqtyreceived > 0  and postatus = '已审批' 
	  order by POItem.ItemSequence )  as xTable 
					Order by POId
	return 0
	end

	-- 未一页
	if @PageMode='5'
	begin  
	  select * from (
	   SELECT    top 1000 
		PO.POId, 
		POItem.POItemId, 
		POItem.ItemSequence as ItemSequence, 
		POItem.ProductId, 
		Product.PrdName as ProductName, 
		Product.ProductDescription, 
		UOM.UOMName AS PurchaseUOM, 
		POItem.ItemQtyRequired, 
		POItem.ItemQtyReceived, 
		POItem.ItemQtyRejected, 
		POItem.DateRequired,
		POItem.POItemStatus
	  FROM  po 	
	  inner join POItem on(poitem.poid = po.poid) 
	  RIGHT OUTER JOIN uom     ON UOM.UOMId = POItem.PurchaseUOMId 
	  RIGHT OUTER JOIN Product ON Product.ProductId = POItem.ProductId 	
	  --LEFT OUTER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
	  where po.poid < @topid and  isnull(poitem.poitemid,'') <> '' and itemqtyrequired + itemqtyrejected - itemqtyreceived > 0  and postatus = '已审批' 
	  order by POItem.ItemSequence )  as xTable 
					Order by POId
	return 0
	end
	SELECT    top 1000 
		PO.POId, 
		POItem.POItemId, 
		POItem.ItemSequence as ItemSequence, 
		POItem.ProductId, 
		PrdName as ProductName, 
		Product.ProductDescription, 
		UOM.UOMName AS PurchaseUOM, 
		POItem.ItemQtyRequired, 
		POItem.ItemQtyReceived, 
		POItem.ItemQtyRejected, 
		POItem.DateRequired,
		POItem.POItemStatus
	  FROM  po 	
	  inner join POItem on(poitem.poid = po.poid) 
	  RIGHT OUTER JOIN uom     ON UOM.UOMId = POItem.PurchaseUOMId 
	  RIGHT OUTER JOIN Product ON Product.ProductId = POItem.ProductId 	
	  --LEFT OUTER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
	  where po.poid >= @topid and  isnull(poitem.poitemid,'') <> '' and itemqtyrequired + itemqtyrejected - itemqtyreceived > 0  and postatus = '已审批' 
	  order by POItem.ItemSequence 
	return 0

END
