
-- =============================================
-- Author:		<OBit Team Andraw>
-- Create date: <2008.8.20>
-- Description:	<获取SysUser系统用户的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SysUserPrintMainView]   
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     
		UserName, 
		UserDescription, 
		 SysUser.IsActivity, 
		 --SysUser.IsAdmin,
		 --SysUser.IsOnline, 
		UserSex, 
		MailAddress,
		SysUser.DivisionId,
		Division.DivisionName,
		Workcenter.SiteId,
		Site.SiteName,
		SysUser.Workcenterid,
		Workcenter.WorkcenterName,
		SysUser.SiteId,
		Site.SiteName,
		--SysUser.IsVendorUser,
		SysUser.CreateDate,
		dbo.fn_DecryptString(UserPassword) AS UserPassword, 
		dbo.fn_DecryptString(UserPassword) AS UserPasswordVerify,
		IsPasswordLongLive,
		IsChangePasswordWhenLogin,
		IsInquireOnlineUser,
		PasswordErrorDate,
		ChangePasswordDate,			
		IsRunSCADADesigner,
		AutoRunPluginCommand,
		LatestActiveResource,
		LatestActivePlugin ,
		LatestActiveDate
	FROM         SysUser 
	left join Division on Division.DivisionId=SysUser.DivisionId
	left join Workcenter on SysUser.workcenterid=Workcenter.WorkcenterId
	left join Site on Site.SiteId = Workcenter.SiteId
	where UserId=@I_PKId
END

