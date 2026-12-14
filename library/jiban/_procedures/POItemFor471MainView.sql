
-- =============================================
-- Author:		<administrator>
-- Create date: <07 23 2009  1:01PM>
-- Description:	为POItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[POItemFor471MainView]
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

	DECLARE @VendorMatMoveId CHAR(12);

	SELECT @VendorMatMoveId = c.VendorMatMoveId
	FROM PO a
	INNER JOIN POItem b ON a.POId = b.POId
	INNER JOIN VendorMatMove c ON a.POName = c.MatMoveName
	WHERE b.POItemId = @I_PKId;


	SELECT
		POItem.ItemSequence as ItemSequence, 
		PrdName as ProductName, 
		Product.ProductDescription, 
		UOM.UOMName AS PurchaseUOM, 
		POItem.ItemQtyRequired, 
		VendorMatMoveItem.ScannedQty,
		POItem.POItemStatus
	  FROM  PO 	
	  INNER JOIN POItem on(poitem.poid = po.poid) 
	  INNER JOIN uom ON UOM.UOMId = POItem.PurchaseUOMId 
	  INNER JOIN Product ON Product.ProductId = POItem.ProductId 	
	  LEFT JOIN VendorMatMoveItem ON POItem.POItemId = VendorMatMoveItem.POItemId AND VendorMatMoveItem.VendorMatMoveId = @VendorMatMoveId
	  where POItem.POItemId = @I_PKId
	  order by POItem.ItemSequence 
			
	return 0

END