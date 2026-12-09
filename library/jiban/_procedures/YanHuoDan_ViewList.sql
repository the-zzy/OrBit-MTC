 
CREATE PROCEDURE [dbo].[YanHuoDan_ViewList] ---得到验货单 AcceptanceList验收元对象用
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

 SELECT CheckOutOfTheBox.CheckOutOfTheBoxId AS YanHuoDanId,  CheckOutOfTheBox.CheckOutOfTheBoxSN AS YanHuoDan, 
 ProductRoot.ProductName AS '设备代码', Product.ProductDescription AS '名称', 
                Product.ProductDescription_1 AS '规格', CheckOutOfTheBox.ManufacturingNumber  
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                CheckOutOfTheBox ON Product.ProductId = CheckOutOfTheBox.CheckOutOfEquipmentId
 

END


