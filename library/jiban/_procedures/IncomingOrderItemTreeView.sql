
-- =============================================
-- Author:		<benson>
-- Create date: <2016-04-22>
-- Description:	为IncomingOrderItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IncomingOrderItemTreeView]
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
	
	if @I_ParentPKId<>''
	begin 
		SELECT 
			VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.LineSequence,
			Vendor.VendorName+' '+Vendor.VendorAbbr as VendorName,
			Product.PrdName AS ProductName,
			po.poname,poitem.ItemSequence,
			CASE  VendorDeliveryItemStatus WHEN
               '00' THEN '新建'  WHEN '10' THEN '启动批号' WHEN '15' THEN '已点收' WHEN '20' THEN '错误' WHEN '30' THEN '已点收' WHEN '35' THEN '已报检' 
			    WHEN '40' THEN '入库失败' WHEN '50' THEN '已完成' END  AS 状态,
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery, 
			Convert(decimal(18,2),ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(VendorDeliveryItem.startlotqty, 0), 0)) AS NStartedQty,			
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived) as ItemQtyReceived,
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected,	
			Product.ProductDescription
		FROM         VendorDeliveryItem WITH(NOLOCK)
		INNER JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId 
	 	left JOIN po ON po.poId = VendorDeliveryItem.poid 
		LEFT JOIN poitem ON poitem.poitemid = VendorDeliveryItem.poitemid 
		LEFT JOIN Vendor on Vendor.VendorId=VendorDeliveryItem.VendorId
			WHERE  VendorDeliveryItem.VendorDeliveryId=@I_ParentPKId and ISNULL(VendorDeliveryItem.DeleteFlag,'') IN ('','0')
		--ORDER BY ProductName
		return 0

	end

	if @I_PKId<>''
	begin
		SELECT 
			VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.LineSequence,
			Vendor.VendorName+' '+Vendor.VendorAbbr as VendorName,
			[dbo].[RemoveZero](ProductRoot.ProductName) AS ProductName,
			Product.ProductDescription,
				CASE  VendorDeliveryItemStatus WHEN
               '00' THEN '新建'  WHEN '10'  THEN '启动批号'  WHEN '15' THEN '已点收' WHEN '20' THEN '错误' WHEN '30' THEN '已点收'  WHEN '35' THEN '已报检' 
			    WHEN '40' THEN '入库失败' WHEN '50' THEN '已完成' END  AS 状态,
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery, 
			Convert(decimal(18,2),ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(VendorDeliveryItem.startlotqty, 0), 0)) AS NStartedQty,			
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived) as ItemQtyReceived,
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected	
		FROM         VendorDeliveryItem 
		INNER JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId 
		INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId 
		LEFT JOIN Vendor on Vendor.VendorId=VendorDeliveryItem.VendorId
		where VendorDeliveryItem.VendorDeliveryItemId=@I_PKId and ISNULL(VendorDeliveryItem.DeleteFlag,'')IN ('','0')
		ORDER BY ProductName
		return 0
	end

	SELECT 
		VendorDeliveryItem.VendorDeliveryItemId, VendorDeliveryItem.LineSequence,
		Vendor.VendorName+' '+Vendor.VendorAbbr as VendorName,
		ProductRoot.ProductName + ' ' + Product.ProductRevision AS ProductName,
		Product.ProductDescription,
			CASE  VendorDeliveryItemStatus WHEN
               '00' THEN '新建'  WHEN '10' THEN '启动批号'  WHEN '15' THEN '已点收' WHEN '20' THEN '错误' WHEN '30' THEN '已点收'  WHEN '35' THEN '已报检' 
			    WHEN '40' THEN '入库失败' WHEN '50' THEN '已完成' END  AS 状态,
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery, 
		Convert(decimal(18,2),ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(VendorDeliveryItem.startlotqty, 0), 0)) AS NStartedQty,			
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived) as ItemQtyReceived,
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected	
	FROM         VendorDeliveryItem WITH(NOLOCK)
	INNER JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId 
	INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId 
	LEFT JOIN Vendor on Vendor.VendorId=VendorDeliveryItem.VendorId
		where ISNULL(VendorDeliveryItem.DeleteFlag,'')IN ('','0')
	ORDER BY ProductName
    return 0
END

