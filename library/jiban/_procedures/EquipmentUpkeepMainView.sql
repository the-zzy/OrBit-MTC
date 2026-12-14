
-- =============================================
-- Author:		<1002873>
-- Create date: <11 13 2023  2:24PM>
-- Description:	为EquipmentUpkeep创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentUpkeepMainView]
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
                TVEquipmentId,
                EquipmentNum,
                WorkcenterName,
                CheckItem,
                CheckItemResult,
                CheckDate,
                DealType,
                AssetDetailid,
                TVEquipmentCheckItemId,
                b.UserDescription,
                c.PersonName,
                company,
                a.IsCancel
			FROM        EquipmentUpkeep a WITH (nolock)
			LEFT JOIN SysUser b ON a.UserId = b.UserId
			LEFT JOIN PersonInfo c ON a.AuditUser = c.PersonNumber
			where EquipmentUpkeepId=@I_PKId
			return 0

END