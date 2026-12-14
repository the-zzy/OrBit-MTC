-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-05>
-- Description:	为MiscDelivery创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MiscDeliveryMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	
    SELECT  VendorDelivery.VendorDeliveryName AS MiscDeliveryName,
            VendorDelivery.VendorDeliveryStatus + ' ' + VendorDeliveryStatusTable.BillStatesDescription AS MiscDeliveryStatus,
            VendorDelivery.VendorId, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
            VendorDelivery.VendorDeliveryDescription AS MiscDeliveryDescription, VendorDelivery.DeliveryPlanDate,
            VendorDelivery.Driver, VendorDelivery.Truck, VendorDelivery.DeliveryTrueDate,SysUser.UserName AS CREATEUSER
    FROM    VendorDelivery
    LEFT  JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
    LEFT JOIN (
                SELECT  BillStates.BillStates, BillStates.BillStatesDescription
                FROM    Bill
                LEFT OUTER JOIN BillStates ON Bill.BillId = BillStates.BillId
                WHERE   ( Bill.BillName = N'MiscDelivery' )
              ) AS VendorDeliveryStatusTable ON VendorDelivery.VendorDeliveryStatus = VendorDeliveryStatusTable.BillStates
	LEFT JOIN dbo.SysUser ON SYSUSER.UserId=VENDORDELIVERY.CreateUserId --RAOYM
    WHERE   ( dbo.VendorDelivery.VendorDeliveryId = @I_PKId );

 
    RETURN 0;

END;



