
-- =============================================
-- Author:		<Wang AL>
-- Create date: <03  3 2020 11:01AM>
-- Description:	为MIPOProduct创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MIPOProductMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.MIPOProductId, a.ProductId, b.prdname AS ProductName, a.Vendor_ProductKey, a.Vendor_ProductDesc
    FROM    MIPOProduct a
    LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
    WHERE   MIPOProductId = @I_PKId;
    RETURN 0;

END;

