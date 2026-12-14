
-- =============================================
-- Author:		<1001714>
-- Create date: <09 28 2018  9:57AM>
-- Description:	为ExceptionTimeSet创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ExceptionTimeSetMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.ExceptionTimeSetId, ExceptionDate, SOName, MOName, WorkcenterName, ExceptionStartTime, ExceptionEndTime, ApplyPersonId,a.ProductName,
            p.PersonName AS ApplyPerson, BatchQty, CustName, CASE WHEN NeedSendToOA = 1 THEN '需发送OA'
                                                                  ELSE '不发送OA'
                                                             END AS NeedSendToOA, ExceptionSort, ExceptionTimes,
            LineStaffQty, StaffArrange, ExceptionType, a.IsMove, a.MoveDept, a.MoveUser, a.DutyDept, a.DutyUser,
            b.UserDescription AS Operator, a.CheckDate, a.CheckFlag, c.UserDescription AS CheckUser, 
			a.SJCheckDate,a.SJCheckFlag, d.UserDescription AS SJCheckUser, SJRemark, ExceptionDesc,
            a.RemindMsg, a.CreateDate, a.IsPayBonus, a.MoveDeptId, a.MoveUserId, a.DutyDeptId, a.DutyUserId,a.IsOffDuty,a.OffDutyReason
    FROM    ExceptionTimeSet a
    LEFT JOIN dbo.SysUser b ON b.UserId = a.Operator
    LEFT JOIN dbo.SysUser c ON c.UserId = a.CheckUser
	LEFT JOIN dbo.SysUser d ON d.UserId = a.SJCheckUser
    LEFT JOIN dbo.PersonInfo p ON p.PersonNumber = a.ApplyPersonId
    WHERE   ExceptionTimeSetId = @I_PKId;
    RETURN 0;

END;















