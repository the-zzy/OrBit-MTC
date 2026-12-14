
-- =============================================
-- Author:		<benson>
-- Create date: <03 24 2015 11:44AM>
-- Description:	为Product_CollectSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Product_CollectSettingMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT 
		Product_CollectSetting.Product_CollectSettingId,
		Product_CollectSetting.SpecificationId,
		SpecificationRoot.SpecificationName,	
		Product_CollectSetting.Sequence,
		Product_CollectSetting.CollectItemId,		
		CollectItem.CollectItemName,
		Product_CollectSetting.CollectGroup,
		Product_CollectSetting.ProductId as ItemProductId,
		ProductRoot.ProductName as ItemProductName,
		Product.ProductDescription as ItemProductDescription,
		Product_CollectSetting.PairField,
		Product_CollectSetting.IsSole,
		Product_CollectSetting.IsEqual,
		Product_CollectSetting.IsEqualStep,
		Product_CollectSetting.CreateDate,
		Product_CollectSetting.ModifyDate
	FROM        Product_CollectSetting
	inner join CollectItem on CollectItem.CollectItemId=Product_CollectSetting.CollectItemId
	inner join Specification on Specification.SpecificationId=Product_CollectSetting.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	left join Product on Product.ProductId=Product_CollectSetting.ItemProductId
	left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	where Product_CollectSettingId=@I_PKId
	return 0

END