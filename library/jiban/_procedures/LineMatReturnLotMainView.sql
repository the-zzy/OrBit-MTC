
-- =============================================
-- Author:		<1001714>
-- Create date: <06 28 2020  9:38PM>
-- Description:	为LineMatReturnLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineMatReturnLotMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.LineMatReturnLotId, a.ProductName, a.LotSN, a.WorkcenterName, a.VendorId AS VendorCode, a.VendorName,
            a.MatSize, a.NGLocation, CASE WHEN a.NGType = 1 THEN '来料不良'
                                          WHEN a.NGType = 2 THEN '来料破屏'
                                          WHEN a.NGType = 3 THEN '制程不良'
                                          WHEN a.NGType = 4 THEN '制程破屏'
                                          WHEN a.NGType = 5 THEN '良品'
                                          WHEN a.NGType = 6 THEN '其它'
                                     END AS NGType, a.NGDesc, a.NGRemark, a.QCChecker, a.QCCheckDate
    FROM    LineMatReturnLot a ( NOLOCK )
    --LEFT JOIN LineMatReturn c ( NOLOCK ) ON c.LineMatReturnId = a.LineMatReturnId
    WHERE   a.LineMatReturnLotId = @I_PKId; 

    RETURN 0;

END;
