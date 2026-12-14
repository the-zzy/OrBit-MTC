
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MOItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOItemSTDMainView]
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
		MOItem.MOItemId, 
		MOItem.MOId, 
		MOItem.ProductId, 
		MOItem.ParentBOMId, 
		MOItem.BOMLevel, 
		MOItem.LineSequence, 
		[dbo].[RemoveZero](ProductRoot.ProductName) as ProductName, 
		Product.ProductDescription, 
		SpecificationRoot.SpecificationName, 
		MOItem.ItemQtyRequired, 
		MOItem.ItemQtyIssued, 
		MOItem.ItemQtyDone, 
		MOItem.BOMQtyRequired, 
		UOM.UOMName, 
		MOItem.CreateDate
	FROM         Specification 
	INNER JOIN SpecificationRoot ON Specification.SpecificationRootId = SpecificationRoot.SpecificationRootId 
	RIGHT OUTER JOIN MOItem 
	INNER JOIN Product ON MOItem.ProductId = Product.ProductId 
	INNER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId 
	LEFT OUTER JOIN UOM ON Product.UsageUOMId = UOM.UOMId 
	LEFT OUTER JOIN BOMRoot 
	INNER JOIN BOM ON BOMRoot.BOMRootId = BOM.BOMRootId ON MOItem.ParentBOMId = BOM.BOMId ON 
		Specification.SpecificationId = MOItem.SpecificationId
	where MOItemId=@I_PKId
	return 0

END

