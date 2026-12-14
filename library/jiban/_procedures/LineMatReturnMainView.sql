
-- =============================================
-- Author:		<1001714>
-- Create date: <06 28 2020  9:37PM>
-- Description:	为LineMatReturn创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineMatReturnMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  LineMatReturnId, a.MOId, RIGHT(b.MOName, 10) AS MOName, p.prdname ProductName, POItemId, RtnOperator, BoxSN,
            BoxQty, CASE WHEN a.BoxStatus = '1' THEN '未封箱'
                         WHEN a.BoxStatus = '2' THEN '已封箱'
                    END AS BoxStatus, InDate, InOperator, a.InQty, a.LGORT, SyncSAPStatus, SyncSAPUser, SyncSAPDate,
            SAPDocNo, SAPMsg, a.CreateUserId, a.CreateDate
    FROM    LineMatReturn a ( NOLOCK )
    LEFT JOIN dbo.MO b ( NOLOCK ) ON a.MOId = b.MOId
    LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
    WHERE   LineMatReturnId = @I_PKId;
    RETURN 0;

END;



