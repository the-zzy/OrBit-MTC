
-- =============================================
-- Author:		<andraw>
-- Create date: <10 19 2016  9:53AM>
-- Description:	为DCTrialProduceMaterial创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DCTrialProduceMaterialMainView]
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
			    DCTrialProduceMaterial.DCTrialProduceMaterialId, 
                DCTrialProduceMaterial.MOId,
				[dbo].[RemoveZero](MO.MOName) MOName,
                DCTrialProduceMaterial.WorkcenterId,
				Workcenter.WorkcenterName,
                StartQuantity,
                --case when  StartStatus='0' then '待启动' when StartStatus='1' then '已启动' else '已关闭' end StartStatus,
                DCTrialProduceMaterial.ModifyUserId,
				a.UserName as ModifyUserName,
                DCTrialProduceMaterial.ModifyDate,
                DCTrialProduceMaterial.CreateUserId,
				b.UserName as CreateUserName,
				DCTrialProduceMaterial.CreateDate
			FROM        DCTrialProduceMaterial
			            inner join MO on MO.MOId=DCTrialProduceMaterial.MOId
						       inner join Workcenter on Workcenter.WorkcenterId=DCTrialProduceMaterial.WorkcenterId
							       inner join SysUser a on a.UserId=DCTrialProduceMaterial.ModifyUserId
								          inner join SysUser b on b.UserId=DCTrialProduceMaterial.CreateUserId     
			where DCTrialProduceMaterialId=@I_PKId
			return 0

END