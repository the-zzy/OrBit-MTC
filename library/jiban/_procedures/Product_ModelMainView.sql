

-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Product主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[Product_ModelMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--PRINT @I_PKId
	--RETURN -1
	
	SELECT   
		a.productid,
		a.prdname AS productname,
		b.models ,
		a.ProductDescription,
		b.CommodityInspectionModelId
	FROM  Product a
	  LEFT JOIN dbo.CommodityInspectionModel b ON(b.CommodityInspectionModelId = a.modelid)
	WHERE   a.ProductId = @I_PKId
	return 0
  

END


