
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06 18 2020  3:23PM>
-- Description:	为ProductEntryItemSTD创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductEntryItemSTDMainView]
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
			   ProductEntryItemSTDID,
			   ProductEntrySTDId,
			   PEISTD.ItemSequence,
			   PEISTD.ProductId,
			   ProductName,
			   ProductDescription,
			   PEISTD.ItemQtyEntry,
			   PEISTD.WorkcenterId,
			   WorkcenterDescription
			FROM   ProductEntryItemSTD	PEISTD
			INNER JOIN 	 dbo.Product ON  PEISTD.ProductId   = dbo.Product.ProductId
			INNER JOIN dbo.ProductRoot ON PRODUCT.ProductId = dbo.ProductRoot.DefaultProductId
			LEFT JOIN  PO  ON  PEISTD.POId =  PO.POId
			LEFT JOIN  dbo.POItem ON PO.POId = dbo.POItem.POId
			INNER JOIN  dbo.Workcenter ON PEISTD.WorkcenterId = Workcenter.WorkcenterId
			where ProductEntryItemSTDId=@I_PKId
			return 0

END
