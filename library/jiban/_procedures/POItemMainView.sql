
-- =============================================
-- Author:		<administrator>
-- Create date: <07 23 2009  1:01PM>
-- Description:	为POItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[POItemMainView]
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
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT     
			POItem.POItemId, 
			POItem.POId, 
			[dbo].[RemoveZero](POItem.ItemSequence) as ItemSequence, 
			POItem.ProductId, 
			ProductRoot.ProductName as ProductName, 
			UOM.UOMName AS PurchaseUOM, 
			Convert(float,POItem.ItemQtyRequired) as ItemQtyRequired, 
			Convert(float,(POItem.ItemQtyRequired + ISNULL(RejectedQty,0) - ISNULL(T2.StartedQty,0))) AS NStartedQty,		
			Convert(float,ISNULL(POItem.ItemQtyReceived,0)) as ItemQtyReceived, 
			Convert(float,ISNULL(t2.RejectedQty,0)) as ItemQtyRejected, 
			 	Product.ProductDescription	, Convert(float,ISNULL(T2.SpareQty,0)) as ItemSpareQty,
			POItem.POItemStatus
		FROM  POItem 
		RIGHT JOIN Product ON Product.ProductId = POItem.ProductId 
		RIGHT JOIN UOM ON UOM.UOMId = Product.PurchaseUOMId 
		LEFT JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
		LEFT JOIN (select  sum(case when a.IsSpare=0  then a.lotqty else 0 end)  AS StartedQty,
                            sum(case when a.IsSpare=1  then a.lotqty else 0 end)  AS SpareQty, 
		                    sum( distinct b.ItemQtyRejected ) as RejectedQty,
		                     a.poitemid    
         from VendorDeliveryItemLot a 
	     left join VendorDeliveryItem b on(a.VendorDeliveryItemId = b.VendorDeliveryItemId) 
		 where b.poitemid = @I_PKId
		 group by  a.poitemid ) as t2 on (t2.poitemid = POItem.POItemId)

		where POItem.POItemId=@I_PKId
		order by POItem.ItemSequence
			
	return 0

END