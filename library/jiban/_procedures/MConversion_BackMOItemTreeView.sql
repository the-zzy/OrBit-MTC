
-- =============================================
-- Author:		<hualei01>
-- Create date: <07 15 2020 10:20AM>
-- Description:	为ProductBackMOItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MConversion_BackMOItemTreeView]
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
 

		--获取登陆用户的工厂和部门
	declare @UFactoryId char(12),@UDivisionId char(12)
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	if @I_PKId<>''  
	begin
		SELECT
			PBMI.ProductBackMOItemId ,
			--Workcenter.WorkcenterName as BackWorkcenterName ,
			MO.MOName ,
			ProductTypeSTD.ProductTypeName ,
			WK.WorkcenterName AS BackWorkcenterName,
			wkt.WorkcenterName AS ToWarehouseName,
			ProductRoot.ProductName ,
			Product.ProductDescription ,
			cast(PBMI.BackQty as float) as BackQty,
			UOM.UOMName ,
			PBMI.IsOK ,
			PBMI.BillNumber ,
			PBMI.ProveNumber ,
			PBMI.ProveYear ,
			PBMI.UpLoadDate ,
			PBMI.IsCompete ,
			PBMI.OperatorId ,
			PBMI.Operator ,
			PBMI.CreateDate
		FROM ProductBackMOItem PBMI (nolock)
		--inner join Workcenter on PBMI.BackWorkcenterId = Workcenter.WorkcenterId
		inner join MO (nolock) on MO.MOId = PBMI.MOId
		inner join Product (nolock) on Product.ProductId = PBMI.ProductId
		inner join ProductRoot (nolock) on ProductRoot.ProductRootId = Product.ProductRootId
		Left join ProductTypeSTD (nolock) on ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
		--Left join Product_LGORT on Product_LGORT.ProductId = PBMI.ProductId
		inner join Workcenter WK ON PBMI.BackWorkcenterId = WK.WorkcenterId
		inner join Workcenter WKT ON PBMI.WareHouseId = WKT.WorkcenterId
		Left join UOM (nolock) on UOM.UOMId = PBMI.UOMId
		where 
			ProductBackMOItemId=@I_PKId 
		--and Product_LGORT.FactoryId = @UFactoryId

		return 0
	end
	if @I_ParentPKId<>''
	begin
		SELECT
			PBMI.ProductBackMOItemId ,
			MO.MOName ,
			PBMI.LineSequence,
			ProductTypeSTD.ProductTypeName ,
			WK.WorkcenterName AS BackWorkcenterName,
			wkt.WorkcenterName AS ToWarehouseName,
			ProductRoot.ProductName ,
			Product.ProductDescription ,
			cast(PBMI.BackQty as float) as BackQty,
			UOM.UOMName ,
			PBMI.IsCompete ,
			PBMI.OperatorId ,
			PBMI.Operator ,
			PBMI.CreateDate,
			PBMI.IsOK ,
			PBMI.BillNumber ,
			PBMI.ProveNumber ,
			PBMI.ProveYear ,
			PBMI.UpLoadDate 
		FROM ProductBackMOItem PBMI (nolock)
		INNER JOIN dbo.MConversion ON MConversion.ProductBackId = PBMI.ProductBackId
		inner join MO (nolock) on MO.MOId = PBMI.MOId
		inner join Product (nolock) on Product.ProductId = PBMI.ProductId
		inner join ProductRoot (nolock) on ProductRoot.ProductRootId = Product.ProductRootId
		Left join ProductTypeSTD (nolock) on ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
		Left join Product_LGORT on Product_LGORT.ProductId = PBMI.ProductId and Product_LGORT.FactoryId = @UFactoryId
		Left join UOM (nolock) on UOM.UOMId = PBMI.UOMId
		inner join Workcenter WK ON PBMI.BackWorkcenterId = WK.WorkcenterId
		inner join Workcenter WKT ON PBMI.WareHouseId = WKT.WorkcenterId
		Where
			MConversion.MConversionId = @I_ParentPKId
		
		return 0
	End

	SELECT
		PBMI.ProductBackMOItemId ,
		MO.MOName ,
		PBMI.LineSequence,
		ProductTypeSTD.ProductTypeName ,
		WK.WorkcenterName AS BackWorkcenterName,
		wkt.WorkcenterName AS ToWarehouseName,
		ProductRoot.ProductName ,
		Product.ProductDescription ,
		cast(PBMI.BackQty as float) as BackQty,
		UOM.UOMName ,
		PBMI.IsCompete ,
		PBMI.OperatorId ,
		PBMI.Operator ,
		PBMI.CreateDate,
		PBMI.IsOK ,
		PBMI.BillNumber ,
		PBMI.ProveNumber ,
		PBMI.ProveYear ,
		PBMI.UpLoadDate 
	FROM ProductBackMOItem PBMI (nolock)
	INNER JOIN dbo.MConversion ON MConversion.ProductBackId = PBMI.ProductBackId
	inner join MO (nolock) on MO.MOId = PBMI.MOId
	inner join Product (nolock) on Product.ProductId = PBMI.ProductId
	inner join ProductRoot (nolock) on ProductRoot.ProductRootId = Product.ProductRootId
	Left join ProductTypeSTD (nolock) on ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
	Left join Product_LGORT on Product_LGORT.ProductId = PBMI.ProductId and Product_LGORT.FactoryId = @UFactoryId
	Left join UOM (nolock) on UOM.UOMId = PBMI.UOMId
	inner join Workcenter WK ON PBMI.BackWorkcenterId = WK.WorkcenterId
	inner join Workcenter WKT ON PBMI.WareHouseId = WKT.WorkcenterId

	return 0
END