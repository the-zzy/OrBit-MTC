
-- =============================================
-- Author:		<1001714>
-- Create date: <04  9 2019 10:14PM>
-- Description:	为EquipmentRepairLog创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentRepairLogMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView


    SELECT  AssetType, AssetID, ReceiveDepartment, RepairName, RepairTypeId, CASE WHEN RepairTypeId = '1' THEN '厂内自修'
                                                                                  WHEN RepairTypeId = '2' THEN '厂外维修'
                                                                                  ELSE '其他'
                                                                             END RepairTypeDesc, RepairVendor,
            RepairDate, AssetDescribe, Specification, QTY, FaultDescribe, UsedDept, ReturnRepairTime, RepairState,
            ReturnFactoryTime, TakeTime, ReceiveTime, Remark
    FROM    EquipmentRepairLog
    WHERE   EquipmentRepairLogId = @I_PKId;
    RETURN 0;

END;




