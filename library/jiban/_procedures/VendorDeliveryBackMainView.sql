
-- =============================================
-- Author:		<benson>
-- Create date: <05 27 2016  2:25PM>
-- Description:	为VendorDeliveryBack创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryBackMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT VendorDeliveryBack.VendorDeliveryBackId,
		   VendorDeliveryBack.DeliveryBackName,
		   VendorDeliveryBack.DeliveryBackType,
		   VendorDeliveryBack.DeliveryBackTypeId, 
		   States._NameDesc AS DeliveryBackStatus,
		   VendorDeliveryBack.DeliveryBackDescription,
		   Factory.FactoryId,
		   Factory.FactoryName+' '+Factory.FactoryDescription AS FactoryName,
		   VendorDeliveryBack.WorkcenterId AS WareHouseId,
		   Workcenter.WorkcenterName+' '+Workcenter.WorkcenterDescription AS WareHouseName,
		   VendorDeliveryBack.VendorId,
		   Vendor.VendorName+' '+Vendor.VendorAbbr AS VendorName,
           SysUser2.UserName AS ApproveUserName,
           VendorDeliveryBack.ApproveDate,
           SysUser1.UserName AS CreateUserName,
		   VendorDeliveryBack.CreateDate
	  FROM VendorDeliveryBack
	  LEFT OUTER JOIN [dbo].[GetBillInf]('VendorDeliveryBack','STATE') States ON VendorDeliveryBack.DeliveryBackStatus = States._Name
	  LEFT OUTER JOIN [dbo].[GetBillInf]('VendorDeliveryBack','TYPE') Types ON VendorDeliveryBack.DeliveryBackTypeId = Types._PKId
	 INNER JOIN Vendor ON Vendor.VendorId=VendorDeliveryBack.VendorId
	  LEFT OUTER JOIN Factory ON VendorDeliveryBack.FactoryId = Factory.FactoryId
	  LEFT OUTER JOIN Workcenter ON VendorDeliveryBack.WorkcenterId = Workcenter.WorkcenterId
	  LEFT OUTER JOIN SysUser SysUser1 on SysUser1.UserId=VendorDeliveryBack.CreateUserId
	  LEFT OUTER JOIN SysUser SysUser2 on SysUser2.UserId=VendorDeliveryBack.ApproveUserId
	 where VendorDeliveryBackId=@I_PKId
	return 0

END

