
-- =============================================
-- Author:		<1002873>
-- Create date: <01  4 2024 11:02AM>
-- Description:	为EquipmentRepair创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentRepairMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT EquipmentRepairId, LotSN, ProductType, 
				CASE WHEN Status = 10 THEN '已报修'
					 WHEN Status = 20 THEN '维修中'
					 WHEN Status = 30 THEN '维修完成' ELSE '' END AS Status, 
				FaultDesc, b.PersonName AS SenderOperator, SenderDate, 
				c.PersonName AS ReceiveOperator, ReceiveDate, d.PersonName AS RepairOperator, RepairDate, FaultType, Remark
			FROM EquipmentRepair a
			LEFT JOIN PersonInfo b WITH (NOLOCK) ON a.SenderOperator = b.PersonNumber
			LEFT JOIN PersonInfo c WITH (NOLOCK) ON a.ReceiveOperator = c.PersonNumber
			LEFT JOIN PersonInfo d WITH (NOLOCK) ON a.RepairOperator = d.PersonNumber
			WHERE a.IsCancel = 0
			AND a.EquipmentRepairId=@I_PKId 
			return 0

END