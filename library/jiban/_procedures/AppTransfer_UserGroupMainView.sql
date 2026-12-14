-- =============================================
-- Author:		<henry>
-- Create date: <06 23 2019  7:06PM>
-- Description:	为AppTransfer_UserGroup创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AppTransfer_UserGroupMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   AppTransfer_UserGroup.AppTransferId, AppTransfer_UserGroup.UserGroupId, 
               SysApplication.ApplicationName+'.'+ SysUserGroup.UserGroupName  AS UserGroupName, 
                AppTransfer_UserGroup.CreateUserName, AppTransfer_UserGroup.CreateDate
FROM      AppTransfer_UserGroup INNER JOIN
                SysUserGroup ON AppTransfer_UserGroup.UserGroupId = SysUserGroup.UserGroupId INNER JOIN
                SysApplication ON SysUserGroup.ApplicationId = SysApplication.ApplicationId
			where AppTransfer_UserGroupId=@I_PKId
			return 0

END