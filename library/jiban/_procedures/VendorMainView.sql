-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2009.4.20>
-- Description:	<获取Vendor的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[VendorMainView] @I_PKId CHAR(12) = ''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT  a.VendorId, a.VendorName, a.VendorAbbr, a.ERPID, a.IsVendor, a.VendorDescription, a.BarcodeHeader,
            a.DeleteFlag, a.ERPDate, a.allcheck, a.PurChaseUserid, b.UserName
    FROM    Vendor a
    LEFT JOIN dbo.SysUser b ON b.UserId = a.PurChaseUserid
    WHERE   a.VendorId = @I_PKId;

    RETURN 0;

END;


