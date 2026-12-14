-- =============================================
-- Author:		<OrBit Team,joey>
-- Create date: <2009.4.20>
-- Description:	<获取ProductFamily的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[ProductFamilyMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT   
		ProductFamily.ProductFamilyId, 
		ProductFamily.ProductFamilyName, 
		ProductFamily.ProductFamilyShortName, 
        ProductFamily.ProductFamilyDescription, 
		ProductFamily.DCDateCode,
		ProductFamily.DCLotNO,
		UserCode.UserCodeName AS TotalType, ProductFamily.TotalTypeId
	FROM      ProductFamily 
	LEFT OUTER JOIN UserCode ON ProductFamily.TotalTypeId = UserCode.UserCodeId
	WHERE     (ProductFamily.ProductFamilyId = @I_PKId)
END
