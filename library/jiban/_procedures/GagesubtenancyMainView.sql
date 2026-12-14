
-- =============================================
-- Author:		<administrator>
-- Create date: <01  6 2016  9:24AM>
-- Description:	为Gagesubtenancy创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GagesubtenancyMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT  Gagesubtenancy.GagesubtenancyId,  Gagesubtenancy.GagesubtenancyId, Gagesubtenancy.GagesubtenancySN, 
                Gagesubtenancy.GagesubtenancyDesc, Gagesubtenancy.ByLendingUserId, Gagesubtenancy.LendingUserId, 
                SysUser.UserName AS ByLendingUserNO, SysUser.UserDescription AS ByLendingUserName,
				 SysUser_1.UserName AS LendingUserNO, 
                SysUser_1.UserDescription AS LendingUserName
FROM      Gagesubtenancy INNER JOIN
                SysUser ON Gagesubtenancy.ByLendingUserId = SysUser.UserId INNER JOIN
                SysUser AS SysUser_1 ON Gagesubtenancy.LendingUserId = SysUser_1.UserId
			where GagesubtenancyId=@I_PKId
			return 0

END