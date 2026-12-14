
-- =============================================
-- Author:		<phoenix>
-- Create date: <12 24 2016 10:39AM>
-- Description:	为DeliveryRepeal创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryRepealTreeView]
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
		SELECT    a.DeliveryRepealId,b.ProductDescription,c.ProductName,a.LotSn,iif(RepealStatus='20','已撤销','未撤销') as RepealStatus,
				a.operator,d.PersonName,a.Createdate as '创建时间',iif(RepealStatus='20','[RowColor:X4]','') as colorId
			FROM        DeliveryRepeal a 
			left join product b on a.productid=b.ProductId	
			left join productRoot c on c.DefaultProductId=b.ProductId
			left join PersonInfo d on a.operator=d.PersonNumber		
			where a.DeliveryOrderId=@DeliveryorderId and a.productid=@ProductId
			
		return 0
	end

		SELECT    a.DeliveryRepealId,b.ProductDescription,c.ProductName,a.LotSn,iif(RepealStatus='20','已撤销','未撤销') as RepealStatus,
				 a.operator,d.PersonName,a.Createdate as '创建时间',iif(RepealStatus='20','[RowColor:X4]','') as colorId
			FROM        DeliveryRepeal a 
			left join product b on a.productid=b.ProductId	
			left join productRoot c on c.DefaultProductId=b.ProductId
			left join PersonInfo d on a.operator=d.PersonNumber		
			where a.DeliveryOrderId=@DeliveryorderId and a.productid=@ProductId and a.DeliveryRepealId=@I_PKId

	return 0
END