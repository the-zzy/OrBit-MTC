
-- =============================================
-- Author:		<1001714>
-- Create date: <06 23 2020  7:58PM>
-- Description:	为BGASplitItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BGASplitItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  BGASplitItemId, BGASplitId, a.ScrapType, c.MOName, b.LotSN, d.prdname AS ProductName, ProductQty,a.DutyUser,e.PersonName,f.VendorName,f.VendorAbbr
    FROM    BGASplitItem a
	LEFT JOIN dbo.Lot b ON b.LotId = a.LotId
	LEFT JOIN dbo.MO c ON c.MOId = a.MOId
	LEFT JOIN dbo.Product d ON d.ProductId = a.ProductId
	LEFT JOIN dbo.PersonInfo e ON a.DutyUser = e.PersonNumber AND e.PersonNumber <> ''
	LEFT JOIN dbo.Vendor f ON a.VendorId = f.VendorId
    WHERE   BGASplitItemId = @I_PKId;
    RETURN 0;

END;





