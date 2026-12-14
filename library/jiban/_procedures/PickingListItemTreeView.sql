
-- =============================================
-- Author:		<Gavin>
-- Create date: <03  2 2012  3:21PM>
-- Description:	为PickingListItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PickingListItemTreeView]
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
	--declare @MoProductName nvarchar(30)=''
	--select @MoProductName = b.productname from mo 
	
	 
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	if @I_ParentPKId<>''
	begin
	    -- select top 100 * from PickingList where createdate>= '2018-03-01'
		-- select top 10  * from mo
	    
		select a.PickingListitemId,b.moname,b.SOName,c.ProductName,a.IsSelect,SapIssuedqty,
		QtyRequired as '需求数量',QtyIssued,a.LGORT,d.ProductDescription,a.SapMessage,a.QtyRequired AS Lotqty from PickingListItem a
		   left join mo b on(a.moid = b.moid)
		   left join productroot c on(c.DefaultProductId = a.ProductId) 
		   inner join product  d on(d.productid = a.ProductId)
		where     a.PickingListId=@I_ParentPKId
            
		return 0
	end
	
	if @I_PKId<>''
	begin
		SELECT    
			PickingListItem.PickingListItemId, 
			PickingListItem.PickingListId, 
			PickingListItem.ProductId, 
			ProductRoot.ProductName + ' ' + Product.ProductRevision AS ProductName, 
			Product.ProductDescription, 
			PickingListItem.QtyRequired, 
			LotTable.QtyIssued, 
			MO.MOName,IsSelect,SapIssuedqty,
			Factory.FactoryName,
			Workcenter.WorkcenterName,
			UOM.UOMName AS PickingListUOMName, SapMessage,
			PickingListItem.CreateDate,
			PickingListItem.ModifyDate
		FROM  PickingListItem 
		INNER JOIN Product ON Product.ProductId = PickingListItem.ProductId 
		INNER JOIN ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		INNER JOIN UOM ON UOM.UOMId = PickingListItem.PickingListUOMId 
		LEFT JOIN MO on MO.MOId=PickingListItem.MOId
		LEFT JOIN Factory on Factory.FactoryId=PickingListItem.FactoryId
		LEFT JOIN Workcenter on Workcenter.WorkcenterId=PickingListItem.WorkcenterId
		left outer join (select PickingListItemId,isnull(SUM(Qty),0) as QtyIssued from PickingListItemLot 
			where PickingListItemLot.PickingListItemId=@I_PKId 
			group by PickingListItemId) as LotTable on PickingListItem.PickingListItemId = LotTable.PickingListItemId
		where PickingListItem.PickingListItemId=@I_PKId

		return 0
	end
	
	SELECT     
		PickingListItem.PickingListItemId,
		PickingListItem.PickingListId, 
		PickingListItem.ProductId, 
		ProductRoot.ProductName + ' ' + Product.ProductRevision AS ProductName, 
		Product.ProductDescription, 
		PickingListItem.QtyRequired, 
		LotTable.QtyIssued, 
		MO.MOName,IsSelect,SapIssuedqty,
		Factory.FactoryName,
		Workcenter.WorkcenterName,SapMessage,
		UOM.UOMName AS PickingListUOMName, 
		PickingListItem.CreateDate,
		PickingListItem.ModifyDate
	FROM  PickingListItem 
	INNER JOIN Product ON Product.ProductId = PickingListItem.ProductId 
	INNER JOIN ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	INNER JOIN UOM ON UOM.UOMId = PickingListItem.PickingListUOMId 
	LEFT JOIN MO on MO.MOId=PickingListItem.MOId
	LEFT JOIN Factory on Factory.FactoryId=PickingListItem.FactoryId
	LEFT JOIN Workcenter on Workcenter.WorkcenterId=PickingListItem.WorkcenterId
	left outer join (select PickingListItemId,isnull(SUM(Qty),0) as QtyIssued from PickingListItemLot 
		where PickingListItemLot.PickingListItemId=@I_PKId 
		group by PickingListItemId) as LotTable on PickingListItem.PickingListItemId = LotTable.PickingListItemId   
	
	return 0
END

