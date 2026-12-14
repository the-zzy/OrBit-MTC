
-- =============================================
-- Author:		<yf1002>
-- Create date: <09 22 2022  3:05PM>
-- Description:	为StockIssuedOrderItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockIssuedOrderItemTreeView]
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
			SELECT     *
			FROM        StockIssuedOrderItem
			where StockIssuedOrderItemId=@I_PKId 
			return 0
	END
    if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT a.StockIssuedOrderItemId, b.MOName,k.ProductName AS '工单料号',d.WorkcenterName,c.prdname AS Produtname,
			a.MoRequestQty,a.ReMainQty,a.IssuedQty,a.ReceivedQty AS 已接收数量,a.Remark,c.ProductDescription
			FROM        StockIssuedOrderItem a
			  INNER JOIN mo b ON b.moid = a.moid 
			  INNER JOIN product c ON c.ProductId = a.ProductId
			  INNER JOIN productroot k ON k.DefaultProductId = b.ProductId
			  INNER JOIN dbo.Workcenter d ON d.WorkcenterId = a.WorkCenterid
			where StockIssuedOrderId=@I_ParentPKId 
			    ORDER BY a.seq 
			return 0
	end
		
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        StockIssuedOrderItem
			return 0
END

