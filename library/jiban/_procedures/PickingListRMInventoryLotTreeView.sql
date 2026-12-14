
-- =============================================
-- Author:		<bill>
-- Create date: <03 22 2012  5:48PM>
-- Description:	为PickingListItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PickingListRMInventoryLotTreeView]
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
	
	declare @WorkcenterId char(12)
	declare @ProductId char(12)
	SELECT @WorkcenterId = PickingList.WorkcenterId, @ProductId = PickingListItem.ProductId
	FROM         PickingList INNER JOIN
	PickingListItem ON PickingList.PickingListId = PickingListItem.PickingListId
	WHERE     (PickingListItem.PickingListItemId = @I_ParentPKId)
 
	
	if @I_ParentPKId <> ''
	begin
		SELECT  WW_RMInventory.WWId, WW_RMInventory.LotId, WW_RMInventory.ProductId, VendorDeliveryItemLot.ProductionDate, WW_RMInventory.WorkcenterId, Workcenter.WorkcenterName, WW_RMInventory.CellId, WW_RMInventory.CellName, WW_RMInventory.LotSN,  WW_RMInventory.BoxSN, WW_RMInventory.Qty, UOM.UOMName AS UsageUOMName, 
		Workcenter.WorkcenterDescription,  
		Vendor.VendorName + ' ' + Vendor.VendorDescription AS VendorName
		FROM         Vendor RIGHT OUTER JOIN
		VendorDelivery ON Vendor.VendorId = VendorDelivery.VendorId RIGHT OUTER JOIN
		VendorDeliveryItem ON VendorDelivery.VendorDeliveryId = VendorDeliveryItem.VendorDeliveryId RIGHT OUTER JOIN
		VendorDeliveryItemLot ON VendorDeliveryItem.VendorDeliveryItemId = VendorDeliveryItemLot.VendorDeliveryItemId RIGHT OUTER JOIN
		UOM RIGHT OUTER JOIN
		Product ON UOM.UOMId = Product.UsageUOMId RIGHT OUTER JOIN
		WW_RMInventory INNER JOIN
		Workcenter ON WW_RMInventory.WorkcenterId = Workcenter.WorkcenterId ON Product.ProductId = WW_RMInventory.ProductId ON 
		VendorDeliveryItemLot.LotId = WW_RMInventory.LotId
		WHERE (ISNULL(WW_RMInventory.IsIssueToPickingList, 0) = 0) and (WW_RMInventory.ProductId = @ProductId) 
		and (Workcenter.WorkcenterId = @WorkcenterId)
		ORDER BY VendorDeliveryItemLot.ProductionDate
		return 0
	end
	
	
	
	if @I_PKId<>''
	begin
		 
		return 0
	end
	
		 
		
		return 0
		
		
END