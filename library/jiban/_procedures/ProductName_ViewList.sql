


-- =============================================
-- Author:		<1001815>
-- Create date: <2019.01.08>
-- Description:	<获取料号信息>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[ProductName_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT  Product.prdname, Product.ProductDescription
    FROM    Product
    INNER JOIN ProductRoot ON Product.ProductId = ProductRoot.DefaultProductId
    --WHERE   Product.prdname LIKE '745%';

END;



