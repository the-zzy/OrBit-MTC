

-- =============================================
-- Author:		<administrator>
-- Create date: <07 22 2009  7:33PM>
-- Description:	为Vendor_User创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Vendor_UserMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT     TOP (100) PERCENT dbo.Vendor_User.UserId, dbo.SysUser.UserName, dbo.SysUser.UserDescription
		FROM         dbo.Vendor_User INNER JOIN
							  dbo.SysUser ON dbo.Vendor_User.UserId = dbo.SysUser.UserId
		where Vendor_UserId=@I_PKId


			return 0

END
