 
CREATE PROCEDURE [dbo].[EQDailyCheckMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

  

SELECT   Product.ProductId AS EQDailyCheckEqCodeId, ProductRoot.ProductName AS EQDailyCheckEqCode, Product.ProductDescription AS EQDailyCheckEqName, Product.ProductDescription_1 AS EQDailyCheckEqSpec, 
                Equipment.EquipmentNumber, Equipment.FixedAssetNumber
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                Equipment ON Product.ProductId = Equipment.EquipmentNOId
				WHERE Product.ProductId=@I_PKId

END





