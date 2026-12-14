
-- =============================================
-- Author:		<mhy>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryItemDoTreeView]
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
	DECLARE @ststus VARCHAR(10)=''
	DECLARE @vendordeliveryid VARCHAR(12)=''
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	
	CREATE TABLE #tempdelivery (vendordeliveryid VARCHAR(12),VendordeliveryName VARCHAR(50))
	CREATE INDEX idx_Deliveryid ON #tempdelivery(vendordeliveryid)
	CREATE INDEX idx_DeliveryName ON #tempdelivery(VendordeliveryName)
	INSERT INTO #tempdelivery
	        ( vendordeliveryid ,
	          VendordeliveryName
	         )	
	SELECT vendordeliveryid,VendorDeliveryName  FROM dbo.VendorDelivery WHERE  CreateDate >= GETDATE() - 60
	 AND LEFT(VendordeliveryName,1) IN( '1','2','5','8')


	
	IF @I_PlugInCommand ='DLCD'  -- 屏
	BEGIN
     SELECT a.VendorDeliveryItemId,b.VendorDeliveryName,a.LineSequence,d.POName,e.ItemSequence,
	     c.ProductName,a.ItemQtyDelivery,e.ItemQtyRequired,e.ItemQtyReceived,e.ItemQtyRejected,a.VendordeliveryResitemid
	      FROM vendordeliveryitem a WITH(NOLOCK)
	      INNER JOIN #tempdelivery b ON b.VendorDeliveryId = a.VendorDeliveryId
		  INNER JOIN productroot c WITH(NOLOCK) ON c.DefaultProductId = a.ProductId
		  INNER JOIN po d WITH(NOLOCK) ON d.poid = a.poid
		  INNER JOIN poitem  e WITH(NOLOCK) ON e.POItemId = a.poitemid AND ISNULL(e.ItemQtyReceived,0)  =0
		  WHERE    LEFT(c.ProductName,3) = '316' OR LEFT(c.ProductName,4) IN('P316','N316','K316') 

	END
    IF @I_PlugInCommand ='DLCL'  --- 灯条
	BEGIN
       SELECT a.VendorDeliveryItemId,b.VendorDeliveryName,a.LineSequence,d.POName,e.ItemSequence,
	       c.ProductName,a.ItemQtyDelivery,e.ItemQtyRequired,e.ItemQtyReceived,e.ItemQtyRejected,a.VendordeliveryResitemid
	      FROM vendordeliveryitem a WITH(NOLOCK)
	      INNER JOIN #tempdelivery b ON b.VendorDeliveryId = a.VendorDeliveryId
		  INNER JOIN productroot c WITH(NOLOCK) ON c.DefaultProductId = a.ProductId
		  INNER JOIN po d WITH(NOLOCK) ON d.poid = a.poid
		  INNER JOIN poitem  e WITH(NOLOCK) ON e.POItemId = a.poitemid AND ISNULL(e.ItemQtyReceived,0)  =0
		  WHERE  LEFT(c.ProductName,3) = '532' OR LEFT(c.ProductName,4) IN('P532','N532','K532') 
	end
	IF @I_PlugInCommand ='DLCS'  --- T-CON
	BEGIN
      SELECT a.VendorDeliveryItemId,b.VendorDeliveryName,a.LineSequence,d.POName,e.ItemSequence,
	     c.ProductName,a.ItemQtyDelivery,e.ItemQtyRequired,e.ItemQtyReceived,e.ItemQtyRejected,a.VendordeliveryResitemid
	      FROM vendordeliveryitem a WITH(NOLOCK)
	      INNER JOIN #tempdelivery b ON b.VendorDeliveryId = a.VendorDeliveryId
		  INNER JOIN productroot c WITH(NOLOCK) ON c.DefaultProductId = a.ProductId
		  INNER JOIN po d WITH(NOLOCK) ON d.poid = a.poid
		  INNER JOIN poitem  e WITH(NOLOCK) ON e.POItemId = a.poitemid AND ISNULL(e.ItemQtyReceived,0)  =0
		  WHERE LEFT(c.ProductName,3) = '513' OR LEFT(c.ProductName,4) IN('P513','N513','K513') 
	end

	DROP TABLE #tempdelivery
    return 0
END


--UPDATE  dbo.VendorDeliveryItemLot SET IsCancel = 0 WHERE boxsn ='BFZX000000000216'