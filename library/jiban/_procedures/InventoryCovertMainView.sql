
-- =============================================
-- Author:		<yf1002>
-- Create date: <04 29 2019 10:06AM>
-- Description:	为InventoryCovert创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[InventoryCovertMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.ConvertNumber, a.MBLNR, a.MBLNRBF, a.IsCovert, a.Factory, a.ConvertTxt, a.QtyCovert, a.ProductName,
            a.ReplaceProductName, a.FromLgort, a.ToLgort, b.UOMName, a.SOName, c.UserName, a.CreateDate, a.OANumber,
            a.AdjustType, a.CostCenterCode, a.VendorDeliveryName, a.SapMessage, a.SapMessageBF
    FROM    dbo.InventoryCovert a
    LEFT JOIN dbo.UOM b ON b.UOMId = a.UOMId
    LEFT JOIN dbo.SysUser c ON c.UserId = a.CreateUserId
    WHERE   a.InventoryCovertId = @I_PKId;
    RETURN 0;

END;


