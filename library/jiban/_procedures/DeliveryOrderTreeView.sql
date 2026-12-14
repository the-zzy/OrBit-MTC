
-- =============================================
-- Author:		<andraw>
-- Create date: <04 21 2016 10:38AM>
-- Description:	为DeliveryOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryOrderTreeView]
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

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT   
			DeliveryOrder.DeliveryOrderId, 
			c.OrigDeliveryName AS 出库标识,
			DeliveryOrder.DeliveryOrderName,
	        case DeliveryOrder.DeliveryOrderStatus  when '00' then '新建' WHEN '10' then '未确认' when '20' then '已确认' end MESStatus ,
			convert(nvarchar(10),DeliveryOrder.Createdate,23) as CreateDate,
			DeliveryOrder.DeliveryStatus as SAPStatus
		FROM        DeliveryOrder
		left join Factory on Factory.FactoryId=DeliveryOrder.FactoryId
		LEFT JOIN dbo.OrigDelivery c ON c.OrigDeliveryID = Deliveryorder.OrganID
		where DeliveryOrderId=@I_PKId and ISNULL(DeliveryOrder.DeleteFlag,'')<>'X'
		order by DeliveryOrder.DeliveryOrderName desc

		return 0
	end

	if @I_PlugInCommand='DLOAV'
	begin
		--向前台返回所有的数据时执行
		SELECT   
			DeliveryOrder.DeliveryOrderId, 
			DeliveryOrder.DeliveryOrderName,
			case DeliveryOrder.DeliveryOrderStatus when '00' then '新建' when '10' then '未确认' when '20' then '已确认' end MESStatus ,
			convert(nvarchar(10),DeliveryOrder.Createdate,23) as CreateDate,
			DeliveryOrder.DeliveryStatus as SAPStatus
		FROM        DeliveryOrder
		left join Factory on Factory.FactoryId=DeliveryOrder.FactoryId  and Factory.FactoryName in ('1010','')
		where ISNULL(DeliveryOrder.DeleteFlag,'')<>'X' and DeliveryOrderName<>''
		order by DeliveryOrder.ModifyDate desc
			
		return 0

	end

	if @I_PlugInCommand='DLOTV'
	begin
	    --向前台返回所有的数据时执行
		SELECT   
			a.DeliveryOrderId, 
			d.OrigDeliveryName AS '出库标识',
			a.DeliveryOrderName,
			case a.DeliveryOrderStatus  when '00' then '新建' WHEN '10' then '未确认' when '20' then '已确认' end MESStatus ,
			convert(nvarchar(10),a.Createdate,23) as CreateDate,
			a.DeliveryStatus as SAPStatus
		FROM        DeliveryOrder a
		inner join Factory  c ON c.FactoryId=a.FactoryId and c.FactoryName='1000'
		LEFT JOIN dbo.OrigDelivery d ON d.OrigDeliveryID = a.OrganID
		where ISNULL(a.DeleteFlag,'')<>'X'
		order by a.ModifyDate desc
			
	    return 0
	end
	
	--向前台返回所有的数据时执行
	SELECT 
		DeliveryOrder.DeliveryOrderId, 
		DeliveryOrder.DeliveryOrderName,
		case DeliveryOrder.DeliveryOrderStatus  when '00' then '新建' WHEN '10' then '未确认' when '20' then '已确认' end MESStatus ,
		convert(nvarchar(10),DeliveryOrder.Createdate,23) as CreateDate,
		DeliveryOrder.DeliveryStatus as SAPStatus
	FROM        DeliveryOrder WITH(NOLOCK)
	inner join DeliveryOrderItem  WITH(NOLOCK) ON DeliveryOrderItem.DeliveryOrderId=DeliveryOrder.DeliveryOrderId
	inner join Product_LGORT on Product_LGORT.ProductId=DeliveryOrderItem.ProductId
	inner join Factory on Factory.FactoryId=Product_LGORT.FactoryId
	where ISNULL(DeliveryOrder.DeleteFlag,'')<>'X' and Factory.FactoryName in ('1000','1010') AND DeliveryOrder.Createdate >= GETDATE() -300
	group by DeliveryOrder.DeliveryOrderId,DeliveryOrder.DeliveryOrderName,DeliveryOrder.DeliveryOrderStatus,
		DeliveryOrder.DeliveryStatus,DeliveryOrder.Createdate,DeliveryOrder.ModifyDate
	order by DeliveryOrder.ModifyDate desc

	return 0


END