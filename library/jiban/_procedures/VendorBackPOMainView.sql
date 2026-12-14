
-- =============================================
-- Author:		<neil>
-- Create date: <02 17 2017 10:02AM>
-- Description:	为VendorBack创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorBackPOMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT     
		VendorBack.VendorBackName, 
		BillStates.BillStatesDescription as VendorBackStates, 
		IsScanToItem,
		BillType.BillTypeDescription as VendorBackType,		
		VendorBack.VendorBackDescription, 
		VendorBack.FactoryId,
		Factory.FactoryName+CASE ISNULL(FactoryDescription,'') WHEN '' THEN '' ELSE ' '+FactoryDescription END AS FactoryName,
		VendorBack.VendorId, 
		Vendor.VendorName AS VendorName, 
		VendorBack.WorkcenterId as WareHouseId,
		Workcenter.WorkcenterName as WareHouseName,
		VendorBack.CreateUserId, 
		SysUser_2.UserName AS CreateUserName, 
		VendorBack.CreateDate, 
		SysUser_1.UserName AS ApproveUserName, 
		VendorBack.ApproveDate,
		SysUser_3.UserName as ConfirmUserName,
		VendorBack.ConfirmDate
	FROM         VendorBack 
	LEFT OUTER JOIN Vendor ON VendorBack.VendorId = Vendor.VendorId 
	LEFT OUTER JOIN Factory ON VendorBack.FactoryId = Factory.FactoryId 
	LEFT OUTER JOIN Workcenter ON VendorBack.WorkcenterId = Workcenter.WorkcenterId 
	LEFT OUTER JOIN SysUser AS SysUser_1 ON VendorBack.ApproveUserId = SysUser_1.UserId
	LEFT OUTER JOIN SysUser AS SysUser_2 ON VendorBack.CreateUserId = SysUser_2.UserId
	LEFT OUTER JOIN SysUser AS SysUser_3 ON VendorBack.ConfirmUserId = SysUser_3.UserId
	left outer join (SELECT BillStates.BillStates,BillStates.BillStatesDescription
		FROM         Bill INNER JOIN
		BillStates ON Bill.BillId = BillStates.BillId
		where Bill.BillName = 'VendorBack') as BillStates on  VendorBack.VendorBackStates = BillStates.BillStates
	left outer join (SELECT BillType.BillTypeName,BillType.BillTypeDescription
		FROM         Bill INNER JOIN
		BillType ON Bill.BillId = BillType.BillId
		where Bill.BillName = 'VendorBack') as BillType on  VendorBack.VendorBackType = BillType.BillTypeName
	where VendorBackId=@I_PKId

	return 0

END



