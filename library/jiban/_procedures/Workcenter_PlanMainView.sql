
-- =============================================
-- Author:		<ldm>
-- Create date: <04 18 2017  3:46PM>
-- Description:	为Workcenter_Plan创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Workcenter_PlanMainView]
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
				a.Workcenter_PlanId ,  
                a.PlanDate,
                a.WorkcenterId,
                a.PlanQnty,
				b.WorkcenterName,
				a.CreateUserId
			FROM        Workcenter_Plan a
			left join Workcenter b on a.WorkcenterId=b.WorkcenterId
			where Workcenter_PlanId=@I_PKId
			return 0

END