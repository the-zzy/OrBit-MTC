
-- =============================================
-- Author:		<1001714>
-- Create date: <05 20 2021  8:19AM>
-- Description:	为PlacodeBorrow创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PlacodeBorrowMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.PlacodeBorrowId, a.BorrowName, a.WorkShop, ToWorkShop, a.SOName, RIGHT(b.MOName, 10) AS MOName,
            p.prdname AS ProductName, x.PersonName, z.PersonName AS RecUserName, a.CreateDate, a.RecDate
    FROM    PlacodeBorrow a ( NOLOCK )
    LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
    LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
    LEFT JOIN dbo.PersonInfo x ON a.Operator = x.PersonNumber
    LEFT JOIN dbo.PersonInfo z ON a.RecUser = z.PersonNumber
    WHERE   PlacodeBorrowId = @I_PKId; 
    RETURN 0;

END;


