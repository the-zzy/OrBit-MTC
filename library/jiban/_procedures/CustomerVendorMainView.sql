-- =============================================
-- Author:		<billy>
-- Create date: <2019.12.30>
-- Description:	<客户供应商维护Vendor的主视图>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[CustomerVendorMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT 
		Vendor.VendorId,
		Vendor.VendorName,
		Vendor.VendorAbbr,
		Vendor.VendorDescription,
		dbo.fn_DecryptString(UserPassword) AS UserPassword, 
		DeleteFlag
	FROM   Vendor
	WHERE   (Vendor.VendorId = @I_PKId)
END
