 
CREATE PROCEDURE [dbo].[GageLentReturnHistoryMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	 SELECT   Equipment.EquipmentNumber, GageLentReturnHistory.EventUserNO, GageLentReturnHistory.EventUserName, 
                GageLentReturnHistory.EventStr, GageLentReturnHistory.brokerageNO, GageLentReturnHistory.brokerageName, 
                GageLentReturnHistory.EventDate, GageLentReturnHistory.EquipmentId
FROM      GageLentReturnHistory INNER JOIN
                Equipment ON GageLentReturnHistory.EquipmentId = Equipment.EquipmentId
				WHERE Equipment.EquipmentId=@I_PKId
			return 0

END