
-- =============================================
-- Author:		<bill>
-- Create date: <03  6 2012 11:13AM>
-- Description:	为ProductEntry创建主视图
-- Revision: 1.00
-- 采购入库单
-- =============================================
CREATE PROCEDURE [dbo].[ProductEntryDeliveryMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     ProductEntry.ProductEntryName, ProductEntry.ProductEntryDescription, VendorDelivery.VendorDeliveryName, 
			ProductEntry.VendorId, Vendor.VendorName + ' ' + Vendor.VendorDescription AS VendorName, ProductEntry.WorkcenterId, Workcenter.WorkcenterName +' '+Workcenter.WorkcenterDescription as WorkcenterName, 
			Workcenter.ProductStoreType AS ProductStoreTypeId, ProductStoreTable.ProductStoreType, ProductEntry.CreateUserId, 
			SysUser.UserName AS CreateUserName, ProductEntry.CreateDate
			FROM         (SELECT     ParameterValue AS ProductStoreTypeID, ParameterDescription AS ProductStoreType
			FROM          SysParameter
			WHERE      (ParameterName = '[ProductStore Type]')) AS ProductStoreTable RIGHT OUTER JOIN
			Workcenter ON ProductStoreTable.ProductStoreTypeID = Workcenter.ProductStoreType RIGHT OUTER JOIN
			ProductEntry INNER JOIN
			SysUser ON ProductEntry.CreateUserId = SysUser.UserId INNER JOIN
			Vendor ON ProductEntry.VendorId = Vendor.VendorId ON Workcenter.WorkcenterId = ProductEntry.WorkcenterId LEFT OUTER JOIN
			VendorDelivery ON ProductEntry.VendorDeliveryId = VendorDelivery.VendorDeliveryId
			where ProductEntryId=@I_PKId
			return 0

END

 