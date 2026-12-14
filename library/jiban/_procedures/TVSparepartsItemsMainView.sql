

-- =============================================
-- Author:		<ldm>
-- Create date: <05 12 2017  4:27PM>
-- Description:	为TVSparepartsItems创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[TVSparepartsItemsMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			--SELECT     
   --             MOId,
   --             MOItemId,
   --             ProductId,
   --             ItemInQnty,
   --             UserId
			--FROM        TVSparepartsItems
			--where TVSparepartsItemsId=@I_PKId

   select 
		TVSparepartsItemsId, 
        TVSparepartsItems.MOId,
        TVSparepartsItems.MOItemId,
        TVSparepartsItems.ProductId,
        TVSparepartsItems.UserId,
		TVSparepartsItems.CreateDate,
        [dbo].[RemoveZero](ProductRoot.ProductName) as ProductName,   			
		Product.ProductDescription ,
		TVSparepartsItems.ItemInQnty,
		Convert(decimal(18,2),MOItem.ItemQtyRequired) as ItemQtyRequired ,
		SysUser.UserDescription
   from TVSparepartsItems
   inner join Product on Product.ProductId=TVSparepartsItems.ProductId
   inner join ProductRoot on Product.ProductRootId = ProductRoot.ProductRootId
   inner join MOItem on MOItem.MOItemId=TVSparepartsItems.MOItemId
   inner join SysUser on SysUser.UserId=TVSparepartsItems.UserId
   where TVSparepartsItemsId=@I_PKId

			return 0

END




