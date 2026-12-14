
-- =============================================
-- Author:		<andraw>
-- Create date: <04 21 2016 10:39AM>
-- Description:	为DeliveryOrderItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryOrderItemLotTreeView]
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

	declare @DeliveryOrderId char(12)
	declare @ProductId char(12)

	set @DeliveryorderId=''
	set @ProductId=''

	select 
		@DeliveryOrderId=DeliveryOrderId,
		@ProductId=ProductId 
	from DeliveryOrderItem 
	where DeliveryOrderItemId=@I_ParentPKId
	
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		select	
			ShipPallet.PalletSN,
			ShipBox.BoxSN,
			WW_FGInventory.LotSN,
			CONVERT(varchar(20),OutDate,120) as OutDate
		from WW_FGInventory 
		left join ShipBox on ShipBox.LotId=WW_FGInventory.LotId and ShipBox.IsCancel=0
		left join ShipPallet on ShipPallet.BoxSN=ShipBox.BoxSN and ShipPallet.IsCancel=0
		where WW_FGInventory.DeliveryOrderId=@DeliveryOrderId and WW_FGInventory.ProductId=@ProductId and WW_FGInventory.IsCancel=0
		order by ShipPallet.PalletSN,WW_FGInventory.LotSN,ShipBox.BoxSN  

		return 0
	end

	return 0
END

--select convert(char(20),getdate(),120)