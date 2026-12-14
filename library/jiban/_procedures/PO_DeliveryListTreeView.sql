
-- =============================================
-- Author:		<administrator>
-- Create date: <07 23 2009  1:01PM>
-- Description:	为POItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PO_DeliveryListTreeView]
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


	--SET @I_ReturnMessage = 'ServerMessage:' + @I_ParentPKId
	--return 0

		
	if @I_ParentPKId<>''
 BEGIN
          DECLARE @productid VARCHAR(12)= '';
          DECLARE @vendorid VARCHAR(12)= '';
          DECLARE @poitemid VARCHAR(12)= '';
          DECLARE @qty DECIMAL(18, 2)= 0;
          DECLARE @productname VARCHAR(30) = '';
          SELECT Vendordeliveryitemid,
		      SUM(CASE WHEN checkqty >0 AND issap = 1 THEN checkqty ELSE 0 END ) AS  receivedqty,
			  SUM(CASE WHEN checkqty >0 AND issap <> 1 THEN checkqty ELSE 0 END ) AS  nocomfirqty,
			  SUM(CASE WHEN checkqty <0  THEN checkqty ELSE 0 END ) AS  rejectqty INTO #temppo
			   FROM dbo.IQCCheckinLot  WHERE poitemid = @I_ParentPKId group BY Vendordeliveryitemid
		
          SELECT  a.VendorDeliveryItemid,a.poitemid,  d.POName AS 采购单, c.ItemSequence AS 行项目,c.Comfirm AS 排期 , c.ItemQtyRequired PO订单数量, c.ItemQtyReceived PO入库数量,
                    b.VendorDeliveryName 送货单, a.ItemQtyDelivery 送货单数量,a.ItemQtyReceived AS 送货单接收数,
					e.receivedqty AS 入库数量,e.nocomfirqty AS 未入数量,e.rejectqty AS  退货数,
					 a.CreateDate 送货单创建时间,CASE WHEN a.DeleteFlag <>''  THEN  '已删除' ELSE  '正常' END 状态,a.SapRejectqty AS 退可制单
          FROM      VendorDeliveryItem a
                    INNER JOIN dbo.VendorDelivery b ON (a.VendorDeliveryId = b.VendorDeliveryId)
                    INNER JOIN POItem c ON (c.POItemId = a.POItemId)
                    INNER JOIN PO d ON (d.POId = a.POId)
					LEFT JOIN #temppo e ON(e.Vendordeliveryitemid = a.VendorDeliveryItemId)
          WHERE     a.poitemid = @I_ParentPKId ;
		  DROP TABLE #temppo
          RETURN 0;
END;

	
	 -- 第一页

END

--SELECT DISTINCT DeleteFlag FROM vendordeliveryitem 

-- select top 100 * from poitem
