
-- =============================================
-- Author:		<1001942>
-- Create date: <07  2 2021  2:25PM>
-- Description:	为VendorMatMove创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorMatMoveMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  MatMoveName, b.UserCodeDescription AS MoveType, CASE WHEN Good_Bad = 1 THEN '良品'
																 WHEN a.Good_Bad = 0 THEN '不良品'
                                                                 WHEN Good_Bad = 4 THEN '残品'
                                                            END AS Good_Bad, VendorId,
            CASE WHEN DocStatus = '00' THEN '新建'
                 WHEN DocStatus = '40' THEN '待审核'
                 WHEN DocStatus = '50' THEN '完成'
            END AS DocStatus, IsCheck, CheckDate, CreateUserId
    FROM    VendorMatMove a
    LEFT JOIN dbo.UserCode b ON a.MoveTypeId = b.UserCodeId
    WHERE   VendorMatMoveId = @I_PKId;
    RETURN 0;

END;




