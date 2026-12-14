
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MOItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

SELECT     dbo.MOItem.MOItemId, dbo.MOItem.MOId, dbo.MOItem.ProductId, dbo.MOItem.ParentBOMId, dbo.MOItem.BOMLevel, dbo.MOItem.LineSequence, 
                      dbo.ProductRoot.ProductName, dbo.Product.ProductDescription, dbo.SpecificationRoot.SpecificationName, dbo.MOItem.ItemQtyRequired, 
                      dbo.MOItem.ItemQtyIssued, dbo.MOItem.ItemQtyDone, dbo.MOItem.BOMQtyRequired,dbo.UOM.UOMName, dbo.MOItem.CreateDate
FROM         dbo.Specification INNER JOIN
                      dbo.SpecificationRoot ON dbo.Specification.SpecificationRootId = dbo.SpecificationRoot.SpecificationRootId RIGHT OUTER JOIN
                      dbo.MOItem INNER JOIN
                      dbo.Product ON dbo.MOItem.ProductId = dbo.Product.ProductId INNER JOIN
                      dbo.ProductRoot ON dbo.Product.ProductRootId = dbo.ProductRoot.ProductRootId INNER JOIN
                      dbo.UOM ON dbo.Product.UsageUOMId = dbo.UOM.UOMId LEFT OUTER JOIN
                      dbo.BOMRoot INNER JOIN
                      dbo.BOM ON dbo.BOMRoot.BOMRootId = dbo.BOM.BOMRootId ON dbo.MOItem.ParentBOMId = dbo.BOM.BOMId ON 
                      dbo.Specification.SpecificationId = dbo.MOItem.SpecificationId
where MOItemId=@I_PKId
return 0

END