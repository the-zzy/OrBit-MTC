

-- =============================================
-- Author:		<Wang RT>
-- Create date: <2021.05.13>
-- Description:	<获取散件订单组件号>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[KDModuleName_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT c.prdname AS ProductName FROM dbo.KDOrderInfo a
	LEFT JOIN dbo.KDOrderItem b ON b.KDOrderInfoId = a.KDOrderInfoId
	LEFT JOIN dbo.Product c ON b.ProductId = c.ProductId
	WHERE a.OrderName = 'ZZ' + @QueryParameter AND ISNULL(c.prdname,'') <> ''
	ORDER BY c.prdname

END











