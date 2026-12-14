CREATE PROCEDURE [dbo].[DeliveryOrderItemLotlcdTreeView]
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
		SELECT a.DeliveryOrderItemlotid,a.PalletSn, a.lotsn,d.prdname,a.boxqty AS lotqty,f.WorkcenterName AS 仓库,e.flat AS 仓位,b.CustomerOrder,
		   CASE WHEN g.lotsn IS NOT NULL  THEN '条码已转库' ELSE '条码未转库' END AS 库存条码, CASE WHEN b.DeleteFlag = 'X' THEN '已删除' ELSE '正常' END AS 有效,
		   case  when ISNULL(a.PointFlat,0)=1 then '已点收' else '' end as '点收状态',d.ProductDescription
		   FROM deliveryorderitemlot a
		   INNER JOIN dbo.DeliveryOrderItem b ON b.DeliveryOrderitemId = a.DeliveryOrderitemId
		   INNER JOIN dbo.DeliveryOrder c ON c.DeliveryOrderId = b.DeliveryOrderId
		   INNER JOIN product d ON d.ProductId = b.ProductId
		   LEFT JOIN dbo.Shelves e ON e.ShelvesId = a.shelvesid
		   LEFT JOIN dbo.Workcenter f ON f.WorkcenterId = a.lgortid
		   LEFT JOIN dbo.WW_RMInventory g WITH(NOLOCK) ON g.lotsn = a.lotsn 
		---   LEFT JOIN ( SELECT predeliveryorderinstockitem f ON f.deliveryorderitemid = b.deliveryorderitemid
		 WHERE a.DeliveryOrderItemid = @I_ParentPKId

		return 0
	end

	return 0
END

