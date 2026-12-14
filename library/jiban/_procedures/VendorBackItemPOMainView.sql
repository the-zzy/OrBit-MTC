
-- =============================================
-- Author:		<neil>
-- Create date: <02 17 2017 10:02AM>
-- Description:	为VendorBackItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorBackItemPOMainView]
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
		VendorBackItem.ItemSequence,
		ProductRoot.ProductName ,
		Product.ProductDescription,
		PO.POName,
		POItem.POItemId ,
		PO.POId,
		POItem.ProductId,
		VendorBackItem.BackQty,
		VendorBackItem.RealBackQty,
		VendorBackItem.ModifyDate
	FROM        VendorBackItem
	left join Product on VendorBackItem.ProductId = Product.ProductId
	left join ProductRoot on ProductRoot.ProductRootId = Product.ProductRootId
	left join POItem on VendorBackItem.POItemId = POItem.POItemId
	left join PO on POItem.POId=PO.POId
	where VendorBackItemId=@I_PKId

	return 0

END



