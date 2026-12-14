-- =============================================
-- Author:		<1001815>
-- Create date: <01  7 2019  2:53PM>
-- Description:	为CustomerMateriel创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.CustomerMaterielMainView @I_PKId CHAR(12) = '' --主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
    -- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --执行MainView,注意：以下过程必须根据业务的需求进行调整
    --如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT
        ProductName,
        CustomerProductName,
        CustomerProductNameDescribe,
		FirstProject,
        project,
        Sku,
        SkuDescribe,
        PowerBoard,
        MESPowerBoard,
        MainBoard,
        MESMainBoard,
        TconBoard,
        MESTconBoard,
        OCBoard,
        MESOCBoard,
        IsCancel,
        Extend1,
        Extend2,
        Extend3,
        Extend4,
        Extend5,
        StockQty,
        CustomerId,
        CustomerName
    FROM CustomerMateriel
    WHERE CustomerMaterielId = @I_PKId
        AND IsCancel = 0;
    RETURN 0;

END;



