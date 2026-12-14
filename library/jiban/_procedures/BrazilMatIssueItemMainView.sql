
-- =============================================
-- Author:		<1001714>
-- Create date: <01  6 2020  8:07PM>
-- Description:	为BrazilMatIssueItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BrazilMatIssueItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		
    SELECT  a.BrazilMatIssueItemId, a.MOId, RIGHT(b.MOName, 10) AS MOName, c.prdname AS ProductName
    FROM    BrazilMatIssueItem a
    LEFT JOIN dbo.MO b ON b.MOId = a.MOId
    LEFT JOIN dbo.Product c ON c.ProductId = b.ProductId
    WHERE   BrazilMatIssueItemId = @I_PKId;
    RETURN 0;

END;

