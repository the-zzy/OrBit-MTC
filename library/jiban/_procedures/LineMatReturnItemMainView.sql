
-- =============================================
-- Author:		<1001714>
-- Create date: <06 28 2020  9:38PM>
-- Description:	为LineMatReturnItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineMatReturnItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT a.LineMatReturnId,  a.LineMatReturnLotId, c.BoxSN, c.BoxQty, a.LotSN, a.QCChecker, a.NGRemark, a.NGDesc, a.QCCheckDate
    FROM    LineMatReturnLot a ( NOLOCK )
    LEFT JOIN LineMatReturn c ( NOLOCK ) ON c.LineMatReturnId = a.LineMatReturnId
    WHERE   a.LineMatReturnLotId = @I_PKId; 

    RETURN 0;

END;
