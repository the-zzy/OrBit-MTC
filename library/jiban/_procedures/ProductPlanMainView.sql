

-- =============================================
-- Author:		<1001815>
-- Create date: <01  9 2019  4:42PM>
-- Description:	为ProductPlan创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductPlanMainView]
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
			    ProductPlanId,     
                conn_id,
                batch_id,
				project,
				responsible,
                plan_date,
                lifnr,
				group_level,
				product_type,
                product_id,
                product_desc,
                sku,
                sku_desc,
				unit,
                plan_quan,
                actual_quan,
                reason,
				IsUpload,
				memo
				
			FROM        ProductPlan
			where ProductPlanId=@I_PKId
			return 0

END
