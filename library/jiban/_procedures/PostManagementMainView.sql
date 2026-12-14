

-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取岗位管理的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[PostManagementMainView] @I_PKId CHAR(12) = ''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT  SysUser.UserId, SysUser.UserName, SysUser.UserDescription, SysUser.UserSex, SysUser.IsActivity,
            dbo.fn_DecryptString(SysUser.UserPassword) AS UserPassword,
            dbo.fn_DecryptString(SysUser.UserPassword) AS UserPasswordVerify, SysUser.IsPasswordLongLive,
            SysUser.IsChangePasswordWhenLogin, SysUser.ChangePasswordDate, Division.DivisionId, Division.DivisionName,
            SysUser.CreateDate, SysUser.MailAddress, SysUser.Phone, SysUser.FactoryId, Factory.FactoryName, Site.SiteId,
            Factory.FactoryName + ' ' + Site.SiteName AS SiteName, Product.ProductId,
            ProductRoot.ProductName + ' ' + ProductRevision AS ProductName, SysUser.CheckStartDate, SysUser.CheckEndDate,
            SysUser.NoCheckEndDate, SysUser.ShiftId, Shift.ShiftName
    FROM    ProductRoot
    RIGHT OUTER JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId
    RIGHT OUTER JOIN Shift
    RIGHT OUTER JOIN SysUser ON Shift.ShiftId = SysUser.ShiftId ON Product.ProductId = SysUser.ProductId
    LEFT OUTER JOIN Factory
    RIGHT OUTER JOIN Site ON Factory.FactoryId = Site.FactoryId ON SysUser.SiteId = Site.SiteId
    LEFT OUTER JOIN Division ON Division.DivisionId = SysUser.DivisionId
    WHERE   SysUser.UserId = @I_PKId;
END;



