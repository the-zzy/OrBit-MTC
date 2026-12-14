
-- =============================================
-- Author:		<liaodm>
-- Create date: <12 12 2019  4:48PM>
-- Description:	为GoodsRule创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GoodsRuleMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  GoodsRuleId, GoodsRule.CustomerId, GoodsRule.ProductId, ProductName, Product.ProductDescription,
            Product.EngDesc, FromLGORT, LGORT, PackingQty, SafeStockQty, a.UserName AS CreateUser, GoodsRule.CreateDate,
            b.UserName AS ModifyUser, GoodsRule.ModifyDate
    FROM    GoodsRule
    LEFT  JOIN Product ON Product.ProductId = GoodsRule.ProductId
    LEFT JOIN SysUser a ON a.UserId = GoodsRule.CreateUserId
    LEFT JOIN SysUser b ON b.UserId = GoodsRule.ModifyUserId
    WHERE   GoodsRuleId = @I_PKId AND GoodsRule.IsCancel = 0;
		
    RETURN 0;

END;


