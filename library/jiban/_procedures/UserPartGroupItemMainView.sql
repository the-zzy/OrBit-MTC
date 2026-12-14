
-- =============================================
-- Author:		<andraw>
-- Create date: <07 14 2016  9:08PM>
-- Description:	为UserPartGroupItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[UserPartGroupItemMainView]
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
		    	UserPartGroupItem.UserPartGroupItemId, 
				UserPartGroupItem.UserId,
				UserPartGroupItem.CreateUserId,
                SysUser.UserName UserName,
                SysUser.UserName CreateUserName ,
				 UserPartGroupItem.CreateDate 
			FROM        UserPartGroupItem
			left join SysUser on SysUser.UserId=UserPartGroupItem.UserId 
			left join SysUser S on S.UserId=UserPartGroupItem.CreateUserId 
			where UserPartGroupItemId=@I_PKId
			return 0

END