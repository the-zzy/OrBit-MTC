 
CREATE PROCEDURE [dbo].[EQMItemMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
 

SELECT   Product.ProductId AS EQMItemEqCodeId, ProductRoot.ProductName AS EQMItemEqCode, 
                Product.ProductDescription AS EQMItemEqName, Product.ProductDescription_1 AS EQMItemEqSpec, 
                Equipment.EquipmentNumber, Equipment.FixedAssetNumber
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
                Equipment ON Product.ProductId = Equipment.EquipmentNOId
				WHERE Product.ProductId=@I_PKId  



END





