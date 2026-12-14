-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为PO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为PO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROC dbo.MIPOMainView @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  PO.POId, PO.POName, UserCode.UserCodeName + ' ' + UserCode.UserCodeDescription AS POType, PO.POStatus,
            PO.RequireNo, PO.PODescription, Vendor.VendorId, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
            Factory.FactoryName, PO.CreateDate, PO.ModifyDate, PO.ERPDate,  CASE WHEN PO.is_asn='X' THEN '是' ELSE '否' end AS is_asn
    FROM    PO
    LEFT JOIN Vendor ON PO.VendorId = Vendor.VendorId
    LEFT JOIN SysUser ON PO.ApproveUserId = SysUser.UserId
    LEFT JOIN SysUser AS SysUser_1 ON PO.CreateUserId = SysUser_1.UserId
    LEFT JOIN UserCode ON UserCode.UserCodeId = PO.POTypeId
    LEFT JOIN Factory ON Factory.FactoryId = PO.FactoryId
    WHERE   POId = @I_PKId;

    RETURN 0;

END; 


