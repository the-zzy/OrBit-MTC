
-- =============================================
-- Author:		<OBit Team  Joey>
-- Create date: <2009.4.21>
-- Description:	<为元字段获取Workcenter清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[SMTMachine_ViewList]
    @QueryParameter NVARCHAR(100) = '' 
    --@I_OrBitUserId CHAR(12) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --DECLARE @WorkcenterId CHAR(12)= '';
    --SELECT  @WorkcenterId = WorkcenterId
    --FROM    SysUser
    --WHERE   UserId = @I_OrBitUserId;
    SELECT  Workcenter_MachineId,MachineNumber
    FROM    Workcenter_Machine a
	LEFT JOIN dbo.Workcenter b ON b.WorkcenterId = a.WorkcenterId
    WHERE   (LEFT(MachineNumber, 1) = 'S'
		OR LEFT(MachineNumber, 1) = 'A' --增加A类机器编号 dongl
	)
	AND b.WorkcenterId IS NOT NULL
	AND a.IsCancel = 0 AND b.IsActivity = 1
    ORDER BY MachineNumber ASC;
    RETURN  0;
END;




