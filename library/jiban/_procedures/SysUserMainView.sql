
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysUser系统用户的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SysUserMainView] @I_PKId CHAR(12) = ''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT  UserName, UserDescription, SysUser.IsActivity, SysUser.IsAdmin, SysUser.IsOnline, UserSex, MailAddress,
            dbo.SysUser.FactoryId, FactoryName, SysUser.DivisionId, Division.DivisionName, SysUser.WorkcenterId,
            Workcenter.WorkcenterName, SysUser.SiteId, Site.SiteName, SysUser.IsVendorUser, SysUser.SAPUser,
            SysUser.CreateDate, dbo.fn_DecryptString(UserPassword) AS UserPassword,
            dbo.fn_DecryptString(UserPassword) AS UserPasswordVerify, IsPasswordLongLive, IsChangePasswordWhenLogin,
            IsInquireOnlineUser, PasswordErrorDate, ChangePasswordDate, IsRunSCADADesigner, AutoRunPluginCommand,
            LatestActiveResource, LatestActivePlugin, LatestActiveDate, SAPReceive, EmployeeNo, SysUser.LGORT
    FROM    SysUser
    LEFT JOIN Division ON Division.DivisionId = SysUser.DivisionId
    LEFT JOIN Workcenter ON SysUser.WorkcenterId = Workcenter.WorkcenterId
    LEFT JOIN Site ON Site.SiteId = SysUser.SiteId
    LEFT JOIN dbo.Factory ON Factory.FactoryId = SysUser.FactoryId
    WHERE   UserId = @I_PKId;
END;





