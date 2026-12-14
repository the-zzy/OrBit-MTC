
-- =============================================
-- Author:		<1001714>
-- Create date: <06  8 2021 10:46AM>
-- Description:	为RepairUserKPI创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[RepairUserKPIMainView]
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
                MOId,
                ProductId,
                PCBType,
                LotId,
                LotSN,
                RepairUser,
                ICQty,
                PBZQty,
                PCSSalary,
                IsKPI,
                KPIDate,
                WorkShop,
                ProcName,
                ResourceId,
                CreateUserId,
                DCRepairRecordId,
                PlugInName,
                RepairDate
			FROM        RepairUserKPI
			where RepairUserKPIId=@I_PKId
			return 0

END