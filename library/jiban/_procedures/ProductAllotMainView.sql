-- =============================================
-- Author:		<neil>
-- Create date: <04  5 2012  1:57PM>
-- Description:	为ProductAllot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductAllotMainView]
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
		ProductAllotName ,
		ProductAllotDescription ,
		PA.ProductAllotType,
		T.BillTypeName + T.BillTypeDescription as ProductAllotTypeName,
		PA.WorkcenterId as FromWareHouseId,
		FW.WorkcenterName as FromWareHouseName,
		PA.ToWorkcenterId as ToWareHouseId,
		TW.WorkcenterName as ToWareHouseName
	FROM ProductAllot PA
	left join WorkCenter FW  (nolock)on FW.WorkCenterid=PA.WorkcenterId
	left join Workcenter TW on TW.WorkcenterId = PA.ToWorkcenterId
	left join
	(SELECT BillTYPE.BillTypeName, 
	          BillTYPE.BillTypeDescription			  
       FROM   BillTYPE 
	   INNER JOIN Bill ON BillTYPE.BillId = Bill.BillId
       WHERE  Bill.BillName = 'ProductAllot') as T on PA.ProductAllotType = T.BillTypeName
	where
		ProductAllotId = @I_PKId
			return 0

END

