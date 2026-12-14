 
CREATE PROCEDURE [dbo].[SparePartsSPECMainView] ---设备备件编码定义 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	 SELECT   Product.ProductId, ProductRoot.ProductName AS SparePartNO,Product.ProductDescription AS SparePartName,
                Product.ProductDescription_1 AS SparePartsTYPE,  UOM.UOMName ,Product.UsageUOMId
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId
				WHERE Product.ProductId=@I_PKId


END







