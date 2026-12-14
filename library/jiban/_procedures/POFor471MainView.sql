

-- =============================================
-- Author:		<administrator>
-- Create date: <07 23 2009  1:01PM>
-- Description:	为PO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[POFor471MainView]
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
		PO.POId, 
		PO.POName, 
		UserCode.UserCodeName+' '+UserCode.UserCodeDescription as POType,
		PO.POStatus,
		PO.PODescription, 
		Vendor.VendorId, 
		Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, 
		Factory.FactoryName,
		IIF(ISNULL(PO.PKBAR, '') = 'X', '是', '否') AS PKBAR,
		PO.CreateDate,
		PO.ModifyDate, 
		PO.ERPDate
	FROM         PO 
	LEFT JOIN Vendor ON PO.VendorId = Vendor.VendorId 
	LEFT JOIN SysUser ON PO.ApproveUserId = SysUser.UserId 
	LEFT JOIN SysUser AS SysUser_1 ON PO.CreateUserId = SysUser_1.UserId
	LEFT JOIN UserCode on UserCode.UserCodeId=PO.POTypeId
	left join Factory on Factory.FactoryId=PO.FactoryId
	where POId=@I_PKId

	return 0

END 