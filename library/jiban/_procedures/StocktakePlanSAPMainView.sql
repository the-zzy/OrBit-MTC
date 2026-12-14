
-- =============================================
-- Author:		<Larry>
-- Create date: <2020-06-19>
-- Description:	为StocktakePlanSAP创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakePlanSAPMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.InventoryCheckItemId, a.werks AS Factory, a.znum AS StocktakePlanNumber, a.meins AS UOM,
            a.matnr AS ProductName, a.lgort AS WareHouseName, a.labst AS SAPWWQty, a.Checkqty AS MESWWQty,
            a.FirstQty AS FirstWWQty, a.Secendeqty AS ReplayWWQty, a.SelectQty AS TakeOutWWQty, b.ProductDescription
    FROM    InventoryCheckItem a
    LEFT JOIN Product b ON a.matnr = b.prdname
    WHERE   InventoryCheckItemId = @I_PKId;
    RETURN 0;

END;



