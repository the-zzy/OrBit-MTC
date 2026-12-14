
-- =============================================
-- Author:		<1001570>
-- Create date: <01 19 2021  3:37PM>
-- Description:	为LineMatVendorType创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineMatVendorTypeMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  BoxSN, BoxQty, b.prdname AS productname, 
                a.ProductId,
            VendorType, VendorName, VendorCode, d.POName ,a.POItemId,
            Operator,IsCompete, a.Createdate
    FROM    LineMatVendorType a
    INNER JOIN dbo.Product b ON b.ProductId = a.ProductId
    LEFT JOIN dbo.POItem c ON c.POItemId = a.POItemId
    LEFT JOIN dbo.PO d ON d.POId = c.POId
    WHERE   LineMatVendorTypeId = @I_PKId;
    RETURN 0;

END;

