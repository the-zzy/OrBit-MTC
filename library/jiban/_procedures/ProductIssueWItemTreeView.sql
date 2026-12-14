-- =============================================
-- Author:		<hualei01>
-- Create date: <08 13 2020  2:06PM>
-- Description:	为ProductIssueItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductIssueWItemTreeView]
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
		SELECT PII.ProductIssueItemId  AS ProductIssueWItemId,
			PII.ProductIssueItemId ,
			PII.ProductId ,
			ProductTypeSTD.ProductTypeName ,
			PR.ProductName ,
			P.ProductDescription ,
			Convert (float, PII.ItemIssuedQty)                                       as ItemIssuedQty ,
			Convert (float, PII.AllotQty)                                            as ProductAllotQty ,
			Convert (float, PII.BackAllotQty)                                        as BackProductAllotQty ,
			Convert (float, isNull (PII.AllotQty, 0) - isNull (PII.BackAllotQty, 0)) ProductLossQty ,
			UOM.UOMName ,
			WorkcenterName                                                           as WarehouseName ,
			P.WHPerson
		FROM ProductIssueItem    PII (NOLOCK)
		INNER JOIN Product       P (NOLOCK) on P.ProductId = PII.ProductId
		INNER JOIN ProductRoot   PR (NOLOCK) on PR.ProductRootId = P.ProductRootId
		inner join Product_LGORT PL (NOLOCK) on PL.ProductId = P.ProductId
											 and PL.ProductId = PII.ProductId
		left join ProductTypeSTD (NOLOCK) on ProductTypeSTD.ProductTypeSTDID = P.ProductTypeSTDID
		left join Workcenter (NOLOCK) on Workcenter.WorkcenterId = PII.WareHouseId
		left join UOM (NOLOCK) on UOM.UOMId = P.UsageUOMId
		where  ProductIssueItemId=@I_PKId 
			return 0
	end


	--向前台返回所有的数据时执行
	SELECT PII.ProductIssueItemId  AS ProductIssueWItemId,
		PII.ProductIssueItemId ,
		PII.ProductId ,
		ProductTypeSTD.ProductTypeName ,
		PR.ProductName ,
		P.ProductDescription ,
		Convert (float, PII.ItemIssuedQty)                                       as ItemIssuedQty ,
		CONVERT(FLOAT, PII.DepositQty)                                           AS DepositQty,
		Convert (float, PII.AllotQty)                                            as ProductAllotQty ,
		Convert (float, PII.BackAllotQty)                                        as BackProductAllotQty ,
	--	Convert (float, isNull (PII.AllotQty, 0) - isNull (PII.BackAllotQty, 0)) ProductLossQty ,
		UOM.UOMName ,
		WorkcenterName                                                           as WarehouseName ,
		P.WHPerson
	FROM ProductIssueItem    PII (NOLOCK)
	INNER JOIN Product       P (NOLOCK) on P.ProductId = PII.ProductId
	INNER JOIN ProductRoot   PR (NOLOCK) on PR.ProductRootId = P.ProductRootId
	--inner join Product_LGORT PL (NOLOCK) on PL.ProductId = P.ProductId
	--									 and PL.ProductId = PII.ProductId
	left join ProductTypeSTD (NOLOCK) on ProductTypeSTD.ProductTypeSTDID = P.ProductTypeSTDID
	left join Workcenter (NOLOCK) on Workcenter.WorkcenterId = PII.WareHouseId
	left join UOM (NOLOCK) on UOM.UOMId = P.UsageUOMId
	where
		ProductIssueId = @I_ParentPKId

	return 0
END


