
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Product主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[ProducBackCellMainView] 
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
		ProductRoot.ProductRootId, 
		product.BackCellName
	FROM     Product (nolock)
	LEFT JOIN Productroot (nolock) ON ProductRoot.ProductRootId = Product.ProductRootId 
	LEFT JOIN ProductTypeSTD (nolock) ON  Product.ProductTypeSTDID = ProductTypeSTD. ProductTypeSTDID
	left join workcenter (nolock) on(workcenter.WorkcenterId = product.WorkCenterId)
	left join location  (nolock)  on(location.locationid = product.locationid) 
	WHERE   (Product.ProductId = @I_PKId)

	return 0
END






