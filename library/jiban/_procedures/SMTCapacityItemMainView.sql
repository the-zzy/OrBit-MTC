
-- =============================================
-- Author:		<phoenix>
-- Create date: <10 12 2016  6:32PM>
-- Description:	为SMTCapacityItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTCapacityItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  SMTCapacityId, MachineTime1, MachineTime2, StandardCapacity, ModifyUserId, a.ModifyPassword,
            b.UserName AS ModifyUser, '' AS ModifyOperator, '' AS Remarks
    FROM    SMTCapacityItem a
    LEFT JOIN SysUser b ON a.ModifyUserId = b.UserId
    WHERE   SMTCapacityItemId = @I_PKId;
    RETURN 0;

END;


