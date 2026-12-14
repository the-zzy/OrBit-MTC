
-- =============================================
-- Author:		<1001714>
-- Create date: <06 29 2020  7:28PM>
-- Description:	为VendorMatBorrowItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorMatBorrowItemMainView]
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
                a.MOId,
				b.MOName,
                PalletSN,
                PalletQty,
                a.POItemId,
                a.ProductId,
				c.prdname,
                VendorMatBorrowId,
                a.CreateUserId
			FROM        VendorMatBorrowItem a
			LEFT JOIN mo b ON b.MOId = a.MOId
			LEFT JOIN dbo.POItem p ON p.POItemId = a.POItemId
			LEFT JOIN dbo.Product c ON c.ProductId = a.ProductId

			where VendorMatBorrowItemId=@I_PKId
			return 0

END
