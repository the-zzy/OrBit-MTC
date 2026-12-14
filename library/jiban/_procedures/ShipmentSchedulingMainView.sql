
-- =============================================
-- Author:		<1001942>
-- Create date: <10 27 2020  9:19PM>
-- Description:	为ShipmentScheduling创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ShipmentSchedulingMainView] 
@I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  ShipmentSchedulingId, ShipmentName, AppointmentDate, FinishDate, a.ExpirationDate, CustomerName, SOName, Model, ProductName,
            Qty, VBELN, TrailerCompany, ContainerType, BookingNote, Remark, POName, c.UserName AS ModifyUserId, ModifyDate,
            b.UserName AS CreateUserId, a.CreateDate
    FROM    ShipmentScheduling a
	LEFT JOIN dbo.SysUser b ON a.CreateUserId = b.UserId
	LEFT JOIN dbo.SysUser c ON a.ModifyUserId = c.UserId
    WHERE   ShipmentSchedulingId = @I_PKId;
    RETURN 0;

END;


