
-- =============================================
-- Author:		<administrator>
-- Create date: <11 25 2015  9:25AM>
-- Description:	为REGEquipment创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[REGEquipmentMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

SELECT   REGEquipment.REGEquipmentId, REGEquipment.REGEquipmentNO, AcceptanceList.AcceptanceListNO AS AcceptanceListNO1,  ProductRoot.ProductName AS EquipmentNO, 
                Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS EquipmentTypeNO,
				REGEquipment.ManufacturingNumber, 
                REGEquipment.AssetNumber, REGEquipment.EquipmentVendor, REGEquipment.PurchasePrice, 
                REGEquipment.PurchaseDate, REGEquipment.WarrantyEndDate, REGEquipment.AcceptanceListId, 
                Workshop.WorkshopNM AS UseDepartment, REGEquipment.InstallationLocation, 
                REGEquipment.UseDepartment AS UseDepartmentId,
                REGEquipment.Remark, REGEquipment.EquipmentNOId
FROM      AcceptanceList RIGHT OUTER JOIN
                REGEquipment INNER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId ON 
                REGEquipment.EquipmentNOId = Product.ProductId LEFT OUTER JOIN
                Workshop ON REGEquipment.UseDepartment = Workshop.WorkshopId ON 
                AcceptanceList.AcceptanceListId = REGEquipment.AcceptanceListId
			where REGEquipmentId=@I_PKId
			return 0

END