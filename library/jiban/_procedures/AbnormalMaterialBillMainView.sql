
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <08  7 2020  2:20PM>
-- Description:	为AbnormalMaterialBill创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AbnormalMaterialBillMainView]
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
			    AbnormalMaterialBillId,
                AbnormalMaterialBillNumber,
                AbnormalMaterialBillDescribe,
                Billtype
				--WorkcenterID AS  WareHouseId,
				--WorkcenterName AS WarehouseName
			FROM        AbnormalMaterialBill
			--INNER JOIN Workcenter ON Workcenter.WorkcenterId = AbnormalMaterialBill.WarehouseID
			where AbnormalMaterialBillId=@I_PKId
			return 0

END

