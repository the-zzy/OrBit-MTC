
-- =============================================
-- Author:		<hualei01>
-- Create date: <09  9 2020  2:15PM>
-- Description:	为VendorDeliveryBackPO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryBackPOMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT VendorDeliveryBackPOId,
	       POName,
		   VendorDeliveryBackPO.POId,
	       POStatus,
		   UserCode.UserCodeName+' '+UserCode.UserCodeDescription as POType,
		   UserName+' '+SysUser.UserDescription AS CreateUser
	  FROM VendorDeliveryBackPO
	  LEFT OUTER JOIN PO ON VendorDeliveryBackPO.POId = PO.POId 
	  LEFT OUTER JOIN UserCode ON UserCode.UserCodeId=PO.POTypeId
	  LEFT OUTER JOIN SysUser ON VendorDeliveryBackPO.CreateUserId = SysUser.UserId
	 WHERE VendorDeliveryBackPOId = @I_PKId

	return 0
END

