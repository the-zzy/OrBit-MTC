-- =============================================
-- Author:		<Alick>
-- Create date: <2020-06-05>
-- Description:	为ProductBackItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE ProductBackItemTreeView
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
	
	
	if @I_PKId<>''
	begin
		SELECT
			PBI.ProductBackItemId ,
			ProductTypeSTD.ProductTypeName ,
			PBI.ProductId ,
			PR.ProductName ,
			P.ProductDescription ,
			cast(PBI.BackQty as float) as BackQty ,
			cast(PBI.AllotQty as float) as AllotQty,
			cast(PBI.LossQty as float) as LossQty,
			cast(PBI.IQCOKQty as float) as IQCOKQty,
			cast(PBI.IQCNGQty as float) as IQCNGQty,
			cast(PBI.StorageQty as float) as StorageQty,
			Workcenter.WorkcenterId as WareHouseId ,
			WorkcenterName WareHouseName
		FROM ProductBackItem as PBI (Nolock)
		inner join Product as P (Nolock) on P.ProductId = PBI.ProductId
		inner join ProductRoot as PR (Nolock) on PR.ProductRootId = P.ProductRootId
		inner JOIN Workcenter ON PBI.WareHouseId = Workcenter.WorkcenterId
		LEFT JOIN ProductTypeSTD ON P.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
		where ProductBackItemId=@I_PKId
			
		return 0
	end

	
	SELECT
		PBI.ProductBackItemId ,
		ProductTypeSTD.ProductTypeName ,
		PBI.ProductId ,
		PR.ProductName ,
		P.ProductDescription ,
		cast(PBI.BackQty as float) as BackQty ,
		cast(PBI.AllotQty as float) as AllotQty,
		cast(PBI.LossQty as float) as LossQty,
		cast(PBI.IQCOKQty as float) as IQCOKQty,
		cast(PBI.IQCNGQty as float) as IQCNGQty,
		cast(PBI.StorageQty as float) as StorageQty,
		Workcenter.WorkcenterId as WareHouseId ,
		WorkcenterName WareHouseName,
		PAI.IsOK
	FROM ProductBackItem as PBI (Nolock)
	inner join ProductBack AS PB(nolock) on PB.ProductBackId = PBI.ProductBackId
	left join ProductAllotItem PAI(nolock) on PB.ProductAllotId=PAI.ProductAllotId
	And pbi.ProductId=PAI.ProductId
	inner join Product as P (Nolock) on P.ProductId = PBI.ProductId
	inner join ProductRoot as PR (Nolock) on PR.ProductRootId = P.ProductRootId
	inner JOIN Workcenter ON PBI.WareHouseId = Workcenter.WorkcenterId
	LEFT JOIN ProductTypeSTD ON P.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
	where
		PBI.ProductBackId = @I_ParentPKId
	return 0

END


