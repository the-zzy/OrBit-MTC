
-- =============================================
-- Author:		<administrator>
-- Create date: <07 23 2009  1:01PM>
-- Description:	为POItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[POItem_Convert_srmTreeView]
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


		--SET @I_ReturnMessage = 'MES:AAAA' + @I_ParentPKId +'/' + @I_PKId

		
	if @I_ParentPKId<>''
	BEGIN
       DECLARE @productid VARCHAR(12)=''
	   DECLARE @vendorid  VARCHAR(12)=''
	   DECLARE @poitemid  VARCHAR(12)=''
	   DECLARE @qty       DECIMAL(18,2)=0
	   DECLARE @productname VARCHAR(30) =''
	   DECLARE @deliverytype VARCHAR(1)
	   SELECT @productid = productid,@vendorid = vendorid,@qty = checkqty ,@productname = ProductName,@deliverytype = LEFT(Deliveryordername,1)
		FROM dbo.IQCCheckinLot WHERE IQCCheckinLotId = @I_ParentPKId AND issap = 2
     IF @deliverytype <> 'B'
	 BEGIN
		SELECT DISTINCT a.poitemid,h.VendorDeliveryItemId,g.VendorDeliveryName,b.poname,a.ItemSequence,a.ItemQtyRequired - a.ItemQtyReceived AS '未入数量',
		       @qty AS '要入库数量',a.ItemQtyRequired - a.ItemQtyReceived - ISNULL(d.ItemQtyDelivery,0)  AS '未启动批号数量',
			   @productname AS '入库料号',c.ProductDescription,a.CreateDate
			   FROM poitem a 
		  INNER JOIN po b ON(b.poid = a.poid) 
		  left JOIN vendordeliveryitem h ON(h.poitemid = a.poitemid AND h.DeleteFlag IN('','0') AND h.ItemQtyDelivery > h.ItemQtyReceived AND h.VendorDeliveryItemStatus <> 5)
		  left JOIN dbo.VendorDelivery g ON(g.VendorDeliveryId = h.VendorDeliveryId)
		  inner JOIN product c ON(c.productid = a.ProductId)		  
		  left JOIN (SELECT poitemid,SUM(ItemQtyDelivery-ISNULL(ItemQtyReceived,0) + ISNULL(ItemQtyRejected,0)) AS ItemQtyDelivery 
		     FROM vendordeliveryitem WHERE  productid = @productid 
			  AND VendorId = @vendorid AND ISNULL(DeleteFlag,'') IN('','0')   GROUP BY poitemid) d 
			 ON (d.poitemid = a.poitemid)
		  where a.productid = @productid AND b.vendorid = @vendorid AND ISNULL(a.ItemQtyRequired,0) - ISNULL(a.ItemQtyReceived,0) > 0
		      AND a.POItemStatus = '交货未完成' AND a.CreateDate >= GETDATE()- 390  --AND  a.CreateDate <= '2018-07-16'
	          AND a.ItemQtyRequired - a.ItemQtyReceived >0
			   ORDER BY a.CreateDate  
		return 0
	   END
	   ELSE
	   BEGIN
	     SELECT DISTINCT a.poitemid,b.poname,a.ItemSequence,a.ItemQtyRequired - a.ItemQtyReceived AS '未入数量',
		       @qty AS '要入库数量',a.ItemQtyRequired - a.ItemQtyReceived - ISNULL(d.ItemQtyDelivery,0)  AS '未启动批号数量',
			   @productname AS '入库料号',c.ProductDescription,a.CreateDate
			   FROM poitem a 
		  INNER JOIN po b ON(b.poid = a.poid) 
		  inner JOIN product c ON(c.productid = a.ProductId)		  
		  left JOIN (SELECT poitemid,SUM(ItemQtyDelivery-ISNULL(ItemQtyReceived,0) + ISNULL(ItemQtyRejected,0)) AS ItemQtyDelivery 
		     FROM vendordeliveryitem WHERE  productid = @productid 
			  AND VendorId = @vendorid AND ISNULL(DeleteFlag,'') IN('','0')   GROUP BY poitemid) d 
			 ON (d.poitemid = a.poitemid)
		  where a.productid = @productid AND b.vendorid = @vendorid AND ISNULL(a.ItemQtyRequired,0) - ISNULL(a.ItemQtyReceived,0) > 0
		      AND a.POItemStatus = '交货未完成' AND a.CreateDate >= GETDATE()- 390  --AND  a.CreateDate <= '2018-07-16'
	          AND a.ItemQtyRequired - a.ItemQtyReceived >0
			   ORDER BY a.CreateDate 
		return 0
	   END
	end

	
	 -- 第一页

END

--SELECT DISTINCT DeleteFlag FROM vendordeliveryitem 

-- select top 100 * from poitem
