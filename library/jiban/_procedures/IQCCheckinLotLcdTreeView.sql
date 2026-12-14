
-- =============================================
-- Author:		<yf1002>
-- Create date: <02 10 2018 11:03AM>
-- Description:	为IQCCheckinLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCCheckinLotLcdTreeView]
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
	DECLARE @productid VARCHAR(12)=''
	DECLARE @vendorid  VARCHAR(12)=''
	DECLARE @deliveryordername VARCHAR(50)=''
	DECLARE @Vendordelvieryresid VARCHAR(12)=''
	DECLARE @Vendordeliveryid VARCHAR(12)=''

	  SET @DeliveryOrderName = '';
                  SELECT   @DeliveryOrderName = DeliveryOrderName
                  FROM     dbo.DeliveryOrder
                  WHERE    DeliveryOrderId = @I_ParentPKId;	


	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
	  -- SELECT @Vendordeliveryid = VendorDeliveryId  FROM dbo.VendorDelivery WHERE VendorDeliveryName = @DeliveryOrderName
         SELECT @vendorid = vendorid,@productid = productid FROM dbo.IQCCheckinLot WITH(NOLOCK) WHERE Deliveryordername=@deliveryordername 
			SELECT    a.iqccheckinlotid, a.Deliveryordername as '送货单号',a.poname,a.Sequence,a.productname,b.ItemQtyDelivery,
			a.checkqty as '待入库数',
			        case when isnull(a.isSap,0) = 5 then '未提交'
					     when isnull(a.isSap,0) = 0 then '已提交'
					     when isnull(a.IsSAP,0) = 1 then '提交成功'
						  when isnull(a.IsSAP,0) = 7 THEN '已换单入库'
						 when isnull(a.IsSAP,0) = 2 then '提交失败' end as '入库状态',
						 c.OpenPoqty    AS '可入数量',
						 SapMesg  as 'SAP 返回信息',a.CreateDate,
						 b.LineSequence ,
						 a.lgort  as '仓位',
						  a.IQCOrdername as '抽检单号',
						 a.modifyremark as '提交内容',
						 a.IQCOBJResult as '抽检结果',
						 a.CreateDate AS '提交日期',
						 h.UserDescription as '提交人',
						 case when  isnull(a.isSap,0)=0   then  '[RowColor:000]' 
					        when  isnull(a.isSap,0) = 5 then '[RowColor:Y5Z]'
							when  isnull(a.isSap,0) = 2 then '[RowColor:Y4Z]'  
							when  isnull(a.isSap,0)  =1 then '[RowColor:YDZ]' 
							end
				            ColorControlId  

			FROM        IQCCheckinLot a
			   left join Vendordeliveryitem b on(b.VendorDeliveryItemId = a.Vendordeliveryitemid )
			    LEFT JOIN sysuser h ON(h.userid = a.CreateUserid)
			   LEFT JOIN (SELECT TOP 1 e.productid,f.vendorid,(ItemQtyRequired - ItemQtyReceived) AS OpenPoqty  
			      FROM poitem e inner JOIN po f ON(e.poid = f.poid AND vendorid = @vendorid AND e.ProductId = @productid) 
				    WHERE e.ItemQtyRequired >e.ItemQtyReceived AND e.ProductId = @productid AND e.createdate>= GETDATE() - 90 ORDER BY OpenPoqty desc) c
					 ON(a.vendorid = c.VendorId AND a.Productid = c.ProductId AND ISNULL(C.OpenPoqty,0) >= A.CheckQty)
			where a.Deliveryordername=@deliveryordername 
			return 0
	end
		
		SELECT @vendorid = vendorid,@productid = productid FROM dbo.IQCCheckinLot WITH(NOLOCK) WHERE Vendordeliveryresid=@I_PKId 	
			--向前台返回所有的数据时执行
			SELECT    a.iqccheckinlotid, a.Deliveryordername as '送货单号',a.poname,a.Sequence,a.productname,b.ItemQtyDelivery,
			a.checkqty as '待入库数',
			        case when isnull(a.isSap,0) = 5 then '未提交'
					     when isnull(a.isSap,0) = 0 then '已提交'
					     when isnull(a.IsSAP,0) = 1 then '提交成功'
						 when isnull(a.IsSAP,0) = 2 then '提交失败' end as '入库状态',
						 c.OpenPoqty    AS '可入数量',
						 SapMesg  as 'SAP 返回信息',a.CreateDate,
						 b.LineSequence ,
						 a.ETENS  as 'SAP序号',
						  a.IQCOrdername as '抽检单号',
						 a.modifyremark as '提交内容',
						 a.IQCOBJResult as '抽检结果',
						 h.UserDescription as '提交人',
						 case when  isnull(a.isSap,0)=0   then  '[RowColor:000]' 
					        when  isnull(a.isSap,0) = 5 then '[RowColor:Y5Z]'
							when  isnull(a.isSap,0) = 2 then '[RowColor:Y4Z]'  
							when  isnull(a.isSap,0)  =1 then '[RowColor:YDZ]' 
							end
				            ColorControlId  



			FROM        IQCCheckinLot a
			   left join Vendordeliveryitem b on(b.VendorDeliveryItemId = a.Vendordeliveryitemid )
			     LEFT JOIN sysuser h ON(h.userid = a.CreateUserid)
			   LEFT JOIN (SELECT TOP 1 e.productid,f.vendorid,(ItemQtyRequired - ItemQtyReceived) AS OpenPoqty  
			      FROM poitem e inner JOIN po f ON(e.poid = f.poid AND f.vendorid = @vendorid AND e.ProductId = @productid) 
				    WHERE e.ItemQtyRequired >e.ItemQtyReceived AND e.ProductId = @productid AND e.createdate>= GETDATE() - 90 ORDER BY OpenPoqty desc) c
					 ON(a.vendorid = c.VendorId AND a.Productid = c.ProductId AND ISNULL(C.OpenPoqty,0) >= A.CheckQty)
			return 0
END