	 --**==================================================------
--****************************************************------
--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新
--****************************************************------
--**==================================================------

-- =============================================
-- Author:      <工号>
-- Create date: 2026-05-19
-- Description: LineException 线体异常记录 - 主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineExceptionMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

 SELECT
        a.LineExceptionId,
        a.WorkcenterId,
        b.WorkcenterName,
        a.ExceptionOption,
        a.ExceptionStatus,
        a.ExceptionReason,
        a.HandleMeasure,
        a.ExceptionEquipment,
        a.ExceptionEndDate,
        a.CreateDate,
        a.ModifyDate,
        a.IsCancel
    FROM    dbo.LineException a WITH(NOLOCK)
    LEFT JOIN dbo.Workcenter b WITH(NOLOCK) ON b.WorkcenterId = a.WorkcenterId
    WHERE   a.LineExceptionId = @I_PKId;

    RETURN 0;
END;
