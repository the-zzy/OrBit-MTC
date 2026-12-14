
-- =============================================
-- Author:		<1001942>
-- Create date: <08 10 2023  6:26PM>
-- Description:	为KDCraftBOMItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDCraftMOItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.LineSequence, a.MtcComponent, b.prdname AS ProductName, a.ItemQtyRequired, a.BOMQtyRequired, AssembleQty,
            c.UOMName, SKDQty, MainboardModuleQty, AccessoryModuleQty, KeypadModuleQty, RearCoverModuleQty,
            SKDPackMaterialsQty, MaterialLayering, Remark
    FROM    dbo.KDCraftMOItem a
    LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
    LEFT JOIN dbo.UOM c ON c.UOMId = a.UOMId
    WHERE   a.KDCraftMOItemId = @I_PKId;
    RETURN 0;

END;

