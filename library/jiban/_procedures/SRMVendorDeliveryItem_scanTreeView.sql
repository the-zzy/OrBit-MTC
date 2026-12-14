
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SRMVendorDeliveryItem_scanTreeView]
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
	declare @vendordeliveryitemid nvarchar(12)
	declare @vendordeliveryid nvarchar(12)
	DECLARE @ststus VARCHAR(10)=''

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	
	if @I_ParentPKId<>''
	begin 
	  -- select @vendordeliveryitemid = vendordeliveryitemid from vendordeliveryitem with(nolock) where VendorDeliveryId=@I_ParentPKId
	   UPDATE a SET a.VendorDeliveryItemStatus = CASE b.IsSAP 
			                             WHEN  1 THEN '50'
							             WHEN  2  THEN '20'
										 WHEN 5   THEN '35'
							              ELSE   a.VendorDeliveryItemStatus end			  
			     FROM dbo.VendorDeliveryItem a
			    INNER JOIN dbo.IQCCheckinLot b ON b.VendorDeliveryitemId = a.VendorDeliveryitemId 
		        WHERE b.VendorDeliveryId = @I_ParentPKId AND b.CheckQty > 0
			  
			

			  SELECT @ststus = MIN(VendorDeliveryItemStatus),@vendordeliveryid = VendorDeliveryid 
			  FROM dbo.VendorDeliveryItem  WHERE VendorDeliveryresId = @I_ParentPKId  GROUP BY VendorDeliveryid 
			  UPDATE VendorDelivery   SET VendorDeliveryStatus = @ststus  WHERE VendorDeliveryId = @vendordeliveryid




		SELECT 
			VendorDeliveryItem.VendorDeliveryItemId, 
			f.vendordeliveryname ,
			CAST(VendorDeliveryItem.LineSequence as int) as LineSequence,
			CASE VendorDeliveryItem.VendorDeliveryItemStatus	
				when '00' then '未点收' when '10' then '已点收' when '30' then '已抽检' when '20' then '已抽检'
				 when '40' then '提交入库' when '50' then '已收货' end as VendorDeliveryItemStatus,
			Product.PrdName AS ProductName,
			Product.ProductDescription,
			PO.POName,
			POItem.ItemSequence as POItemSequence,
			cast(VendorDeliveryItem.ItemQtyDelivery as float) as ItemQtyDelivery, 		
			cast(VendorDeliveryItem.ItemQtyReceived as float) as '已收数量', 
			cast(VendorDeliveryItem.ItemQtyRejected as float)  as '退货数量',
			cast(VendorDeliveryItem.QtyScan as float)  AS '扫描点收数量',
			dbo.VendorDeliveryItem.ETENS AS 'SAP顺序号',
			 case VendorDeliveryItem.VendorDeliveryItemStatus 
			         when  '00'   then  '[RowColor:Y4Z]' 
					 when  '10'   then  '[RowColor:Y5Z]' 
					 when  '30'   then  '[RowColor:YAZ]' 
					 when  '50'   then  '[RowColor:YEZ]' 
					end
				            ColorControlId  

			--cast(VendorDeliveryItem.QtyScan as float)  as '本次接收数量'
		FROM    VendorDeliveryItem 	
		INNER JOIN dbo.VendorDelivery f ON f.VendorDeliveryId = VendorDeliveryItem.VendorDeliveryId
		LEFT JOIN Product  ON VendorDeliveryItem.ProductId = Product.ProductId 
		LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId 
		LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId 
	
		WHERE VendorDeliveryItem. VendorDeliveryresId=@I_ParentPKId
		order by CAST(VendorDeliveryItem.LineSequence as int)

		return 0

	end

	if @I_PKId<>''
	begin
	   -- select @vendordeliveryitemid = vendordeliveryitemid from vendordeliveryitem with(nolock) where VendorDeliveryId=@I_PKId

		SELECT 
			VendorDeliveryItem.VendorDeliveryItemId, 
			CAST(VendorDeliveryItem.LineSequence as int) as LineSequence,
			CASE VendorDeliveryItem.VendorDeliveryItemStatus	
				when '00' then '未点收' when '10' then '已点收' when '30' then '已抽检' when '20' then '已抽检'
				 when '40' then '提交入库' when '50' then '已收货' end as VendorDeliveryItemStatus,
			ProductRoot.ProductName AS ProductName,
			Product.ProductDescription,
			PO.POName,
			POItem.ItemSequence as POItemSequence,
			UOM.UOMName AS PurchaseUOM, 
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery, 
			ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(T2.StartedQty, 0), 0) AS NStartedQty,
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived) as ItemQtyReceived,
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected,
			cast(VendorDeliveryItem.QtyScan as float)  AS '扫描点收数量'
			--RequiredDeliveryDate,
			--T1.IQCResult,
			--SysUser.UserName as IQCUserName,
			--IQCDate
		FROM         VendorDeliveryItem 
		LEFT JOIN ProductRoot on productroot.DefaultProductId = VendorDeliveryItem.ProductId
		LEFT JOIN Product ON VendorDeliveryItem.ProductId = Product.ProductId 
		LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId 
		LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId 
		LEFT JOIN UOM ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId
		LEFT JOIN SysUser On SysUser.UserId=VendorDeliveryItem.IQCUserId
		--LEFT JOIN (SELECT     ParameterValue, ParameterDescription AS IQCResult
		--					FROM          dbo.SysParameter
		--					WHERE      (ParameterName = '[IQC Result]')) AS T1 ON dbo.VendorDeliveryItem.IQCResult = t1.ParameterValue
		LEFT OUTER JOIN (SELECT SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
			FROM  VendorDeliveryItemLot where  Vendordeliveryitemid =@I_PKId and ISNULL(VendorDeliveryItemLot.IsCancel,0)=0
                GROUP BY VendorDeliveryItemId) AS T2 ON VendorDeliveryItem.VendorDeliveryItemId = T2.VendorDeliveryItemId
		where  VendorDeliveryItem.VendorDeliveryItemId=@I_PKId
		order by CAST(VendorDeliveryItem.LineSequence as int)

		return 0
	end

	SELECT 
		VendorDeliveryItem.VendorDeliveryItemId, 
		CAST(VendorDeliveryItem.LineSequence as int) as LineSequence,
		CASE VendorDeliveryItem.VendorDeliveryItemStatus	
			when '00' then '未点收' when '10' then '已点收' when '30' then '已抽检' when '20' then '已抽检'
				 when '40' then '提交入库' when '50' then '已收货' end as VendorDeliveryItemStatus,
		ProductRoot.ProductName AS ProductName,
		Product.ProductDescription,
		PO.POName,
		POItem.ItemSequence as POItemSequence,
		UOM.UOMName AS PurchaseUOM, 
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery, 
		ISNULL(VendorDeliveryItem.ItemQtyDelivery - ISNULL(T2.StartedQty, 0), 0) AS NStartedQty,
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived)  as ItemQtyReceived,
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected,
		cast(VendorDeliveryItem.QtyScan as float)  AS '扫描点收数量',
		dbo.VendorDeliveryItem.ETENS AS 'SAP顺序号'

		--RequiredDeliveryDate,
		--T1.IQCResult,
		--SysUser.UserName as IQCUserName,
		--IQCDate
	FROM         VendorDeliveryItem 
	LEFT JOIN ProductRoot 
	LEFT JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId ON VendorDeliveryItem.ProductId = Product.ProductId 
	LEFT JOIN PO ON PO.POId = VendorDeliveryItem.POId 
	LEFT JOIN POItem ON POItem.POItemId = VendorDeliveryItem.POItemId 
	LEFT JOIN UOM ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId
	LEFT JOIN SysUser On SysUser.UserId=VendorDeliveryItem.IQCUserId
	LEFT JOIN (SELECT     ParameterValue, ParameterDescription AS IQCResult
						FROM          dbo.SysParameter
						WHERE      (ParameterName = '[IQC Result]')) AS T1 ON dbo.VendorDeliveryItem.IQCResult = t1.ParameterValue
	LEFT OUTER JOIN (SELECT SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
		FROM  VendorDeliveryItemLot where ISNULL(VendorDeliveryItemLot.IsCancel,0)=0
                GROUP BY VendorDeliveryItemId) AS T2 ON VendorDeliveryItem.VendorDeliveryItemId = T2.VendorDeliveryItemId
	order by CAST(VendorDeliveryItem.LineSequence as int)

    return 0
END

	--LEFT JOIN SysUser On SysUser.UserId=VendorDeliveryItem.IQCUserId
		--LEFT JOIN (SELECT     ParameterValue, ParameterDescription AS IQCResult
		--					FROM          dbo.SysParameter
		--					WHERE      (ParameterName = '[IQC Result]')) AS T1 ON dbo.VendorDeliveryItem.IQCResult = t1.ParameterValue