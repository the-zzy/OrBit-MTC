

-- =============================================
-- Author:		<ch1001>
-- Create date: <08 31 2017  5:07PM>
-- Description:	为FGLendOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FGLendOrderMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--set @I_ReturnMessage='产品编号不能为空,请更新产品文件！' + @I_PKId
	--return @I_PKId
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     
			    FGLendOrder.LOrderName,
                FGLendOrder.FactoryId,
				factory.FactoryName,
				FGLendOrder.ProductID,
				productroot.productname,
				product.ProductDescription,
				FGLendOrder.QTY,
				sysuser.UserId,
				sysuser.username,
                FGLendOrder.Remark,   
				FGLendOrder.LendQTY,
                FGLendOrder.ReturnQty,
                FGLendOrder.Confirmed
			FROM        FGLendOrder
			  left join sysuser on(sysuser.userid = FGLendOrder.ConfirmUserId)
			  left join productroot on(productroot.DefaultProductId =FGLendOrder.productid)
			  left join factory on(factory.factoryid = FGLendOrder.FactoryId)
			  left join product on(product.productid = ProductRoot.defaultproductid)

			where FGLendOrderId=@I_PKId
			return 0

END
