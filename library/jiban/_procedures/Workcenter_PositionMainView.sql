
-- =============================================
-- Author:		<phoenix>
-- Create date: <08  3 2017 10:52AM>
-- Description:	为Workcenter_Position创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Workcenter_PositionMainView]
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
                Sequence,
                PositionNumber,
                PositionName,               
                b.UserName as  ModifyUser,
                ModifyDate
			FROM        Workcenter_Position a
			left join SysUser b on a.ModifyUserId=b.UserId
			where Workcenter_PositionId=@I_PKId
			return 0

END