
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  2 2020  5:19PM>
-- Description:	为LXPickingList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LXPickingListMainView]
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
                PickingListName,
				OANumber,
                PickingListType,
				PickingListDesc,
				LXPickingList.ToWorkcenterId,
				TW.WorkcenterName ToWorkcenterName,
				LXPickingList.ToVendorId,
				VD.VendorName,
				ISNULL(CostCenterCode,'') AS CostCenterCode,
				MIDOC_NUM
			FROM        LXPickingList
			left join Workcenter TW on  LXPickingList.ToWorkcenterId=TW.WorkcenterId
			left join Vendor VD on LXPickingList.ToVendorId=VD.VendorId
			where LXPickingListId=@I_PKId
			return 0

END




