
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06 16 2020  5:33PM>
-- Description:	为MaterialIssuanceMO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceMOMainView]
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
		MaterialIssuanceMO.MOId,
		MO.MOName,
		MO.MOQtyRequired,
		ProductRoot.ProductName,
		Product.ProductDescription,
		Surface
	FROM        MaterialIssuanceMO
	inner join MO on MO.MOId=MaterialIssuanceMO.MOId
	inner join Product on Product.ProductId=MO.ProductId
	inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	where MaterialIssuanceMOId=@I_PKId
	return 0

END

