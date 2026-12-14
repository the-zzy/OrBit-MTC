
-- =============================================
-- Author:		<benson>
-- Create date: <03 24 2015 11:44AM>
-- Description:	为Product_CollectSetting创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Product_CollectSettingTreeView]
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
			TA.Product_CollectSettingId,
			TA.Sequence,
			SpecificationRoot.SpecificationName,
			CollectItem.CollectItemName,
			TA.CollectGroup,
			ProductRoot.ProductName as ItemProductName,
			TA.PairField,
			TA.IsSole,
			TA.IsEqual,
			TA.IsEqualStep,
			CAST(CASE (select top 1 COUNT(Product_CollectSettingCheckId) from Product_CollectSettingCheck 
				where Product_CollectSettingId=TA.Product_CollectSettingId) when 0 then 0 else 1 end as bit) as IsSettingRule,
			TA.ModifyDate
		FROM        Product_CollectSetting TA
		inner join CollectItem on CollectItem.CollectItemId=TA.CollectItemId
		inner join Specification on Specification.SpecificationId=TA.SpecificationId
		inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
		left join Product on Product.ProductId=TA.ItemProductId
		left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where TA.ProductId=@I_ParentPKId
		order by TA.SpecificationId,CAST(TA.Sequence as int)

		return 0
	end

	if @I_PKId<>''
	begin
		SELECT 
			TA.Product_CollectSettingId,
			TA.Sequence,
			SpecificationRoot.SpecificationName,
			CollectItem.CollectItemName,
			TA.CollectGroup,
			ProductRoot.ProductName as ItemProductName,
			TA.PairField,
			TA.IsSole,
			TA.IsEqual,
			TA.IsEqualStep,
			CAST(CASE (select top 1 COUNT(Product_CollectSettingCheckId) from Product_CollectSettingCheck 
				where Product_CollectSettingId=TA.Product_CollectSettingId) when 0 then 0 else 1 end as bit) as IsSettingRule,
			TA.ModifyDate
		FROM        Product_CollectSetting TA
		inner join CollectItem on CollectItem.CollectItemId=TA.CollectItemId
		inner join Specification on Specification.SpecificationId=TA.SpecificationId
		inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
		left join Product on Product.ProductId=TA.ItemProductId
		left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where TA.Product_CollectSettingId=@I_PKId
		order by TA.SpecificationId,CAST(TA.Sequence as int)

		return 0
	end

	SELECT 
		TA.Product_CollectSettingId,
		TA.Sequence,
		SpecificationRoot.SpecificationName,
		CollectItem.CollectItemName,
		TA.CollectGroup,
		ProductRoot.ProductName as ItemProductName,
		TA.PairField,
		TA.IsSole,
		TA.IsEqual,
		TA.IsEqualStep,
		CAST(CASE (select top 1 COUNT(Product_CollectSettingCheckId) from Product_CollectSettingCheck 
			where Product_CollectSettingId=TA.Product_CollectSettingId) when 0 then 0 else 1 end as bit) as IsSettingRule,
		TA.ModifyDate
	FROM        Product_CollectSetting TA
	inner join CollectItem on CollectItem.CollectItemId=TA.CollectItemId
	inner join Specification on Specification.SpecificationId=TA.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	left join Product on Product.ProductId=TA.ItemProductId
	left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	order by TA.SpecificationId,CAST(TA.Sequence as int)

	return 0
END