
-- =============================================
-- Author:		<bill>
-- Create date: <03 22 2012  5:48PM>
-- Description:	为PickingListItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PickingListItemLotTreeView]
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
	

	--select @I_ParentPKId as aa, @I_PKId as bb
	--return 0
	
	if @I_ParentPKId <> ''
	begin
	   -- select top 100 * from PickingListItemLot where createdate >= '2018-03-13'
	   IF @I_PlugInCommand ='MPCL'
	   BEGIN
         SELECT  b.PickingListItemLotId, a.PickingListName,c.boxsn AS 栈板号,b.lotsn,d.prdname AS Productname,
		 d.ProductDescription,b.LotQty,g.LGORT,f.CustomerOrder,b.Operatorname,a.PickingListDescription
		FROM     PickingList a WITH(NOLOCK)
		      inner join PickingListItem g WITH(INDEX(IX_PickingListItem_3) NOLOCK) on(g.PickingListId = a.Pickinglistid)
		      inner join  PickingListItemLot b WITH(NOLOCK) ON(b.PickingListItemId = g.PickingListItemId)
			  INNER JOIN dbo.WW_RMInventory c ( nolock) ON c.lotsn = b.lotsn 
			  LEFT JOIN  dbo.DeliveryOrderItemlot  e(NOLOCK) ON e.lotsn = c.lotsn
			  LEFT JOIN  dbo.DeliveryOrderItem f (NOLOCK) ON f.DeliveryOrderItemId = e.DeliveryOrderItemid
			  inner join product   d  on(d.ProductId = b.productid)		  		
		where g.PickingListItemId = @I_ParentPKId

	   END
       ELSE
       BEGIN
	   IF EXISTS(SELECT TOP  1 1 FROM dbo.PickingListItemLot WITH(INDEX(IX_PickingListItemLot_3) NOLOCK) WHERE PickingListItemId = @I_ParentPKId)
	   begin
		SELECT  b.PickingListItemLotId, a.PickingListName,b.lotsn,d.prdname AS Productname,d.ProductDescription,b.LotQty,b.Operatorname,a.PickingListDescription
		FROM     PickingList a WITH(NOLOCK)
		      inner join PickingListItem g WITH(NOLOCK) on(g.PickingListId = a.Pickinglistid)
		      inner join  PickingListItemLot b WITH(INDEX(IX_PickingListItemLot_3) NOLOCK) on(b.PickingListItemId = g.PickingListItemId)
		      --inner join productroot c WITH(NOLOCK) on(c.DefaultProductId = b.ProductId)
			  inner join product   d WITH(NOLOCK) on(d.ProductId = b.productid)		  		
		where g.PickingListItemId = @I_ParentPKId
	  END
      ELSE
      BEGIN
        RETURN 0
	  end
	 end
		return 0
	end
	
	
	if @I_PKId<>''
	begin
	SELECT  b.PickingListItemLotId, a.PickingListName,b.lotsn,c.ProductName,d.ProductDescription,b.LotQty,b.Operatorname,a.PickingListDescription
		FROM     PickingList a 
		      inner join PickingListItem g on(g.PickingListId = a.Pickinglistid)
		      inner join  PickingListItemLot b on(b.PickingListItemId = g.PickingListItemId)
		      inner join productroot c on(c.DefaultProductId = b.ProductId)
			  inner join product   d  on(d.ProductId = b.productid)		  		
		where g.PickingListId = @I_PKId
		--return 0

		return 0
	end
	
		SELECT     PickingListItemLot.PickingListItemLotId, PickingListItemLot.PickingListItemId, PickingListItemLot.LotId, PickingListItemLot.LotSN, PickingListItemLot.Qty, 
		PickingListItemLot.StockOutName, SysUser.UserName AS StockOutUserName, PickingListItemLot.StockOutDatetime, 
		SpecificationRoot.SpecificationName, PickingListItemLot.CreateDate 
		FROM         Specification INNER JOIN
		Lot ON Specification.SpecificationId = Lot.SpecificationId INNER JOIN
		SpecificationRoot ON Specification.SpecificationRootId = SpecificationRoot.SpecificationRootId RIGHT OUTER JOIN
		PickingListItemLot ON Lot.LotId = PickingListItemLot.LotId LEFT OUTER JOIN
		SysUser ON PickingListItemLot.StockOutUserId = SysUser.UserId
		
		return 0
		
		
END



