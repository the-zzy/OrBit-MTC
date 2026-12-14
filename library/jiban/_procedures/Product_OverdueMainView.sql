

-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Product主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[Product_OverdueMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT   
		Product.ProductId,
		ProductRoot.ProductName as ProductName,
		Product.OverDue,
		product.QualityStandard,
		Product.ProductFIFO as ProductFIFOId,
	    product.SafeMaterial,overdate,product.bomid,usercode.UserCodeDescription AS Burningtime,
		CASE Product.ProductFIFO when '0' then '不管控' when '1' then '建议' when '2' then '强制' end as ProductFIFO
	FROM     Product 
	LEFT JOIN Productroot ON ProductRoot.ProductRootId = Product.ProductRootId 
	LEFT JOIN usercode ON usercode.UserCodeId = product.bomid
	WHERE   (Product.ProductId = @I_PKId)

	return 0
END


