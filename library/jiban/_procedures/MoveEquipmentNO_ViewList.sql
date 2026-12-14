 
CREATE PROCEDURE [dbo].[MoveEquipmentNO_ViewList] ----得到设备名 元对象EquipmentMove使用
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
 
 SELECT  Equipment.EquipmentId, ProductRoot.ProductName AS MoveEquipmentNO, Product.ProductDescription AS MoveEquipmentName, Product.ProductDescription_1 AS MoveEquipmentSpec,
  Equipment.EquipmentNumber AS MoveEquipmentNumber, 
                Equipment.FixedAssetNumber AS MoveEquipmentFix, Workshop.WorkshopNM AS '当前所在车间'
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                Equipment ON Product.ProductId = Equipment.EquipmentNOId INNER JOIN
                Workshop ON Equipment.WorkshopId = Workshop.WorkshopId
			 
	 
END


