
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  6:28PM>
-- Description:	为MOSMTMountItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTMountItemTreeView]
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
	if @I_ParentPKId<>''
	begin
		SELECT
			distinct
			dbo.SMTMountItem.SMTMountItemId, 
			dbo.SMTMountItem.SMTMountId, 
			dbo.SMTMountItem.SLotNO, 
			dbo.SMTMountItem.ProductId, 
           dbo.ProductRoot.ProductName as ProductName, 
			dbo.SMTMountItem.ContrastSLotNO,
			dbo.Product.ProductDescription, 
			dbo.SMTMountItem.BaseQty,
			dbo.SMTMountItem.FeederModel,
			dbo.SMTMountItem.MountLocation,
			dbo.SMTMountItem.MountItemDescription,
			iif(dbo.SMTMountItemReplace.SMTMountItemId is null,'','[RowColor:XF]') as ColorControlId,
			IsNull(ProductTypeSTD.ProductTypeName,'') as ProductTypeName
		FROM         dbo.SMTMountItem 
		left JOIN dbo.Product ON dbo.SMTMountItem.ProductId = dbo.Product.ProductId 
		left JOIN dbo.ProductRoot ON dbo.Product.ProductRootId = dbo.ProductRoot.ProductRootId		
		Left Join ProductTypeSTD on ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
		left join dbo.SMTMountItemReplace on dbo.SMTMountItemReplace.SMTMountItemId=dbo.SMTMountItem.SMTMountItemId
		where     dbo.SMTMountItem.SMTMountId=@I_ParentPKId

		return 0
	end

	if @I_PKId<>''
	begin
		SELECT 
			distinct    
			dbo.SMTMountItem.SMTMountItemId, 
			dbo.SMTMountItem.SMTMountId, 
			dbo.SMTMountItem.SLotNO, 
			dbo.SMTMountItem.ProductId, 
            dbo.ProductRoot.ProductName as ProductName, 
			dbo.SMTMountItem.ContrastSLotNO, 
			dbo.Product.ProductDescription, 
			dbo.SMTMountItem.BaseQty,
			dbo.SMTMountItem.FeederModel,
			dbo.SMTMountItem.MountLocation,
			dbo.SMTMountItem.MountItemDescription,
			iif(dbo.SMTMountItemReplace.SMTMountItemId is null,'','[RowColor:XF]') as ColorControlId,
			IsNull(ProductTypeSTD.ProductTypeName,'') as ProductTypeName
		FROM         dbo.SMTMountItem 
		left JOIN dbo.Product ON dbo.SMTMountItem.ProductId = dbo.Product.ProductId 
		left JOIN dbo.ProductRoot ON dbo.Product.ProductRootId = dbo.ProductRoot.ProductRootId
		Left Join ProductTypeSTD on ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
		left join dbo.SMTMountItemReplace on dbo.SMTMountItemReplace.SMTMountItemId=dbo.SMTMountItem.SMTMountItemId
		where     dbo.SMTMountItem.SMTMountItemId=@I_PKId

		return 0
	end

	SELECT 
		distinct 
		dbo.SMTMountItem.SMTMountItemId, 
		dbo.SMTMountItem.SMTMountId, 
		dbo.SMTMountItem.SLotNO, 
		dbo.SMTMountItem.ProductId, 
        dbo.ProductRoot.ProductName as ProductName, 
		dbo.SMTMountItem.ContrastSLotNO, 
		dbo.Product.ProductDescription, 
		dbo.SMTMountItem.BaseQty,
		dbo.SMTMountItem.FeederModel,
		dbo.SMTMountItem.MountLocation,
		dbo.SMTMountItem.MountItemDescription,
		iif(dbo.SMTMountItemReplace.SMTMountItemId is null,'','[RowColor:XF]') as ColorControlId
	FROM         dbo.SMTMountItem 
	left JOIN dbo.Product ON dbo.SMTMountItem.ProductId = dbo.Product.ProductId 
	left JOIN dbo.ProductRoot ON dbo.Product.ProductRootId = dbo.ProductRoot.ProductRootId
	left join dbo.SMTMountItemReplace on dbo.SMTMountItemReplace.SMTMountItemId=dbo.SMTMountItem.SMTMountItemId
	return 0
END



