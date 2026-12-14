

-- =============================================
-- Author:		<benson>
-- Create date: <03 16 2015 12:00PM>
-- Description:	为Workcenter_Machine创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Workcenter_MachineMainView]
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
		Workcenter_Machine.Workcenter_MachineId,
		Workcenter_Machine.Sequence,
        Workcenter_Machine.MachineNumber,
		Workcenter_Machine.MachineModel,
		Workcenter_Machine.IsCancel,
		Workcenter_Machine.Manufacturer,
		SysUser.UserName as ModifyUserName,

        Workcenter_Machine.ModifyDate
	FROM        Workcenter_Machine
	left join SysUser on SysUser.UserId=Workcenter_Machine.ModifyUserId
	where Workcenter_MachineId=@I_PKId

	return 0

END

