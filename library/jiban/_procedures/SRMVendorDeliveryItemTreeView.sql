
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SRMVendorDeliveryItemTreeView]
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
	DECLARE @deliveryordername VARCHAR(30)=''
	DECLARE @ststus VARCHAR(10)=''
	DECLARE @postqty DECIMAL(18,4)=0
	DECLARE @maxstatus VARCHAR(10)=''
	DECLARE @sql2 varchar(max)=''
	CREATE TABLE #srminf(srmlineid BIGINT,receivedqty DECIMAL(18,4))
	DECLARE @srmlineid VARCHAR(max)=''

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	IF @I_ParentPKId =''
	BEGIN
      SET @I_ReturnMessage ='ServerMessage: 没有主键值'
	  RETURN 0
	end
     
	if @I_ParentPKId<>''
	begin 
	
		       
			   --SELECT @deliveryordername = Vendordeliveryname FROM dbo.VendorDelivery WITH(NOLOCK) WHERE VendorDeliveryId = @I_ParentPKId

			  
			   --只读服务器
IF CAST(SERVERPROPERTY('MachineName') AS VARCHAR) <>(
                                                           SELECT TOP 1
                                                                    ParameterValue
                                                           FROM     SysParameter
                                                           WHERE    ParameterName = '[Report Server]'
                                                         )
BEGIN
      
           

			     UPDATE a SET VendorDeliveryItemStatus = CASE WHEN b.CheckQty <0  THEN '40'
		                  WHEN b.IsSAP = 1 AND b.CheckQty > 0 THEN '50'
						  WHEN b.IsSAP = 2 THEN '20' 
						   WHEN b.IsSAP =5 THEN '35' 
	                      ELSE VendorDeliveryItemStatus END,a.replacedeliverynum ='SRMVendorDeliveryItemTreeView',
						  ItemQtyRejected =  CASE ISNULL(SapRejectqty,0)  WHEN  0 THEN 0 ELSE (SapRejectqty) END
                       FROM dbo.VendorDeliveryitem a
					       LEFT JOIN dbo.IQCCheckinLot b ON b.Vendordeliveryitemid = a.VendorDeliveryItemId 
	              WHERE a.VendorDeliveryId =@I_ParentPKId	  
			  
			

			  UPDATE a SET a.VendorDeliveryStatus = (SELECT  MIN(ISNULL(VendorDeliveryItemStatus,'00'))  from dbo.VendorDeliveryItem  
			  WHERE VendorDeliveryId = @I_ParentPKId AND VendorDeliveryItemStatus >= '10')
			    FROM   VendorDelivery  a
								WHERE a.VendorDeliveryId = @I_ParentPKId

end

		SELECT DISTINCT
			a.VendorDeliveryItemId, 
			CAST(a.LineSequence as int) as LineSequence,
			CASE 
			   -- WHEN a.DeleteFlag = '1'   THEN '已删除'
				when a.VendorDeliveryItemStatus	= '00'  then '新建' 
				when a.VendorDeliveryItemStatus	= '05'  then '待检' 
				WHEN a.VendorDeliveryItemStatus ='10' then '待检' 
				WHEN a.VendorDeliveryItemStatus ='15' then '送货不足' 
				WHEN a.VendorDeliveryItemStatus ='20' then '入库失败' 
				WHEN a.VendorDeliveryItemStatus ='30' then '已检验'
				WHEN a.VendorDeliveryItemStatus ='35' then '未提交'
				WHEN a.VendorDeliveryItemStatus ='45' then '部分验退'
				WHEN a.VendorDeliveryItemStatus ='50'  then '入库完成'
				WHEN a.VendorDeliveryItemStatus ='70'  then '已换单入库'
				WHEN a.VendorDeliveryItemStatus ='90'  then '已删除'
				when a.VendorDeliveryItemStatus ='40' then '退货' end as VendorDeliveryItemStatus,
			b.PrdName AS ProductName,
			c.POName,K.Vendorname,
			d.ItemSequence as POItemSequence,d.itemqtyRequired - ISNULL(d.itemqtyreceived,0) AS PO未完数量,
			cast(a.ItemQtyDelivery as float) as ItemQtyDelivery, 
			
			a.ItemQtyRejected ,a.srmpost AS SRM报检,
		    CAST(a.ItemQtyDelivery - CASE WHEN a.PostQty = 0 THEN ISNULL(a.ItemQtyReceived,0) + ISNULL(a.ItemQtyRejected,0) ELSE a.PostQty end AS FLOAT) AS 未送数量,
			CAST(a.ItemQtyReceived AS FLOAT) AS 点收确认数量,
			CAST(ISNULL(a.StartLotqty,0) as FLOAT) AS '已启动数量',
			
			h.iqcorder AS 抽检单,a.ReceivedUserId AS '报检ID',a.ReceivedDate AS 报检时间,
			cast(ISNULL(a.IQCConfirmQty,0) as FLOAT) AS 'QC合格数量',					
			a.replaceDeliveryNum AS '更换单号',
			f.IsQMS  as 'QMS',f.MoveDate AS 'QMS报检',
			b.ProductDescription,
			 case  
			         when  a.VendorDeliveryItemStatus	 IN('10','00')   then  '[RowColor:Y4Z]' 
					 when  a.VendorDeliveryItemStatus ='30'   then  '[RowColor:YAZ]' 
					 when  e.issap =2   then  '[RowColor:Y4Z]' 
					 when  a.VendorDeliveryItemStatus IN('50','70')  then  '[RowColor:YEZ]' 

					end
				            ColorControlId  
					

			--cast(VendorDeliveryItem.QtyScan as float)  as '本次接收数量'
		FROM    VendorDeliveryItem a (NOLOCK)
		LEFT JOIN Product b (NOLOCK) ON a.ProductId = b.ProductId 
		LEFT JOIN PO c (NOLOCK) ON c.POId = a.POId 
		LEFT JOIN dbo.Vendor k ON k.VendorId = a.VendorId
		LEFT JOIN POItem d (NOLOCK) ON d.POItemId = a.POItemId 
		LEFT JOIN dbo.IQCOrder h (NOLOCK) ON(h.IQCOrderid = a.IQCOrderid)
		LEFT JOIN dbo.IQCCheckinLot e (NOLOCK) ON (e.Vendordeliveryitemid = a.VendorDeliveryItemId AND e.CheckQty > 0)
		LEFT JOIN dbo.Vendordeliveryresitem f (NOLOCK) ON f.Vendordeliveryresitemid = a.VendordeliveryResitemid
		--LEFT JOIN Vendordeliveryitemlot e ON(e.VendorDeliveryItemId = a.VendorDeliveryItemId AND e.IsCancel = 0)
		
		WHERE a. VendorDeliveryId=@I_ParentPKId --AND a.DeleteFlag IN('0','')
		--GROUP BY a.VendorDeliveryItemId,a.LineSequence,a.VendorDeliveryItemStatus,b.PrdName,c.POName,d.ItemSequence,a.ItemQtyDelivery,
		--         a.IQCConfirmQty,a.ItemQtyReceived,a.ItemQtyRejected,a.ETENS,b.ProductDescription,a.VendorDeliveryItemStatus
		order by CAST(a.LineSequence as int)

		return 0

	end

	if @I_PKId<>''
	begin
	   -- select @vendordeliveryitemid = vendordeliveryitemid from vendordeliveryitem with(nolock) where VendorDeliveryId=@I_PKId

		SELECT DISTINCT
			VendorDeliveryItem.VendorDeliveryItemId, 
			CAST(VendorDeliveryItem.LineSequence as int) as LineSequence,
			CASE VendorDeliveryItem.VendorDeliveryItemStatus	
			    when '00' then '新建' 
				when '05' then '待检' 
				when '10' then '待检' 
				WHEN '15' then '送货不足'
				WHEN '20' then '入库失败' 
				WHEN '30' then '已检验'
				WHEN '35' then '未提交'
				when '40' then '退货' 
				WHEN '45' then '部分验退'
				WHEN '50' then '入库完成'
				WHEN '70' then '已换单入库'
				WHEN '90' then '已删除'
				when '40' then '全退'  end as VendorDeliveryItemStatus,
				---WHEN a.VendorDeliveryItemStatus ='7'  then '已换单入库'
			ProductRoot.ProductName AS ProductName,
			Product.ProductDescription,VendorDeliveryItem.ReceivedUserId AS '报检ID',VendorDeliveryItem.ReceivedDate AS 报检时间,
			PO.POName,
			POItem.ItemSequence as POItemSequence,
			UOM.UOMName AS PurchaseUOM, 
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery, 
			cast(ISNULL(VendorDeliveryItem.IQCConfirmQty,0) as FLOAT) AS '抽检数量',	
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived) as ItemQtyReceived,
			Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected,
			VendorDeliveryItem.srmpost AS 'SRM报检'
			--VendorDeliveryItem.replaceDeliveryNum AS '更换单号'srmpost AS SRM报检,
			--RequiredDeliveryDate,
			--T1.IQCResult,
			--SysUser.UserName as IQCUserName,
			--IQCDate
		FROM         VendorDeliveryItem (NOLOCK)
		LEFT JOIN ProductRoot (NOLOCK) on productroot.DefaultProductId = VendorDeliveryItem.ProductId
		LEFT JOIN Product (NOLOCK) ON VendorDeliveryItem.ProductId = Product.ProductId 
		LEFT JOIN PO (NOLOCK) ON PO.POId = VendorDeliveryItem.POId 
		LEFT JOIN POItem (NOLOCK) ON POItem.POItemId = VendorDeliveryItem.POItemId 
		LEFT JOIN UOM (NOLOCK) ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId
		LEFT JOIN SysUser (NOLOCK) On SysUser.UserId=VendorDeliveryItem.IQCUserId
		--LEFT JOIN (SELECT     ParameterValue, ParameterDescription AS IQCResult
		--					FROM          dbo.SysParameter
		--					WHERE      (ParameterName = '[IQC Result]')) AS T1 ON dbo.VendorDeliveryItem.IQCResult = t1.ParameterValue
		LEFT OUTER JOIN (SELECT SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
			FROM  VendorDeliveryItemLot (NOLOCK) where  Vendordeliveryitemid =@I_PKId and ISNULL(VendorDeliveryItemLot.IsCancel,0)=0
                GROUP BY VendorDeliveryItemId) AS T2 ON VendorDeliveryItem.VendorDeliveryItemId = T2.VendorDeliveryItemId
		where  VendorDeliveryItem.VendorDeliveryItemId=@I_PKId  AND VendorDeliveryItem.DeleteFlag =''
		order by CAST(VendorDeliveryItem.LineSequence as int)

		return 0
	end

	SELECT  DISTINCT
		VendorDeliveryItem.VendorDeliveryItemId, 
		CAST(VendorDeliveryItem.LineSequence as int) as LineSequence,
		CASE VendorDeliveryItem.VendorDeliveryItemStatus	
			    WHEN '00' then '新建' 
				when '05' then '待检'
				WHEN '10' then '待检' 
				WHEN '15' then '送货不足'
				WHEN '20' then '入库失败' 
				WHEN '30' then '已检验'
				WHEN '35' then '未提交'
				when '40' then '退货' 
				WHEN '45' then '部分验退'
				WHEN '50' then '入库完成'
				WHEN '70' then '已换单入库'
				WHEN '90' then '已删除'
				when '60' then '全退'  end as VendorDeliveryItemStatus,
		ProductRoot.ProductName AS ProductName,
		PO.POName,VendorDeliveryItem.ReceivedUserId AS '报检ID',VendorDeliveryItem.ReceivedDate AS 报检时间,
		POItem.ItemSequence as POItemSequence,
		UOM.UOMName AS PurchaseUOM, 
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyDelivery) as ItemQtyDelivery, 
		cast(ISNULL(VendorDeliveryItem.IQCConfirmQty,0) as FLOAT) AS '抽检数量',	
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyReceived)  as ItemQtyReceived,
		Convert(decimal(18,2),VendorDeliveryItem.ItemQtyRejected) as ItemQtyRejected,
		cast(VendorDeliveryItem.QtyScan as float)  as '待入库数量',
		Product.ProductDescription,VendorDeliveryItem.srmpost as 'SRM报检'
		--VendorDeliveryItem.replaceDeliveryNum AS '更换单号'
		--RequiredDeliveryDate,
		--T1.IQCResult,
		--SysUser.UserName as IQCUserName,
		--IQCDate
	FROM         VendorDeliveryItem (NOLOCK)
	LEFT JOIN ProductRoot (NOLOCK)
	LEFT JOIN Product (NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId ON VendorDeliveryItem.ProductId = Product.ProductId 
	LEFT JOIN PO (NOLOCK) ON PO.POId = VendorDeliveryItem.POId 
	LEFT JOIN POItem (NOLOCK) ON POItem.POItemId = VendorDeliveryItem.POItemId 
	LEFT JOIN UOM (NOLOCK) ON UOM.UOMId = VendorDeliveryItem.DeliveryUOMId
	LEFT JOIN SysUser (NOLOCK) On SysUser.UserId=VendorDeliveryItem.IQCUserId
	--LEFT JOIN (SELECT     ParameterValue, ParameterDescription AS IQCResult
	--					FROM          dbo.SysParameter (NOLOCK)
	--					WHERE      (ParameterName = '[IQC Result]')) AS T1 ON dbo.VendorDeliveryItem.IQCResult = t1.ParameterValue
	LEFT OUTER JOIN (SELECT SUM(ISNULL(LotQty, 0)) AS StartedQty, VendorDeliveryItemId
		FROM  VendorDeliveryItemLot (NOLOCK) where ISNULL(VendorDeliveryItemLot.IsCancel,0)=0 
                GROUP BY VendorDeliveryItemId) AS T2 ON VendorDeliveryItem.VendorDeliveryItemId = T2.VendorDeliveryItemId
    WHERE VendorDeliveryItem.DeleteFlag IN('0','')
	order by CAST(VendorDeliveryItem.LineSequence as int)

    return 0
END

  ---UPDATE  a SET a.DeleteFlag ='0'   FROM vendordeliveryitem a WHERE DeleteFlag = '0'

	--LEFT JOIN SysUser On SysUser.UserId=VendorDeliveryItem.IQCUserId
		--LEFT JOIN (SELECT     ParameterValue, ParameterDescription AS IQCResult
		--					FROM          dbo.SysParameter
		--					WHERE      (ParameterName = '[IQC Result]')) AS T1 ON dbo.VendorDeliveryItem.IQCResult = t1.ParameterValue

		--SELECT * FROM vendordelivery WHERE VendorDeliveryName ='N120041100512'
		--SELECT * FROM vendordeliveryitem WHERE VendorDeliveryId ='VDD10000JFUJ'
		--SELECT * FROM dbo.IQCCheckinLot WHERE Deliveryordername ='N120041100512'

