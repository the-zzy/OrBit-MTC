--**==================================================------
--****************************************************------
--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新
--****************************************************------
--**==================================================------

-- =============================================
-- 1. LineExceptionConfig MainView - 查询单条记录
-- =============================================
CREATE PROCEDURE [dbo].[LineExceptionConfigMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    
    SELECT 
        LineExceptionConfigId,
        LineExceptionConfig.WorkcenterId,
        ConfigType,
        ExceptionEquipment,
        a.PersonNumber AS HandlerUserName,
        IsActive,
        b.PersonNumber AS CreateUserNa ,
  		c.WorkcenterName,
 
        Remark
    FROM LineExceptionConfig WITH(NOLOCK)
	LEFT JOIN dbo.PersonInfo a ON  HandlerUserId=a.PersonInfoId
	LEFT JOIN dbo.PersonInfo b ON  LineExceptionConfig.CreateUserId=b.PersonInfoId
	LEFT JOIN dbo.Workcenter c ON c.WorkcenterId = LineExceptionConfig.WorkcenterId
    WHERE LineExceptionConfigId = @I_PKId ;
    
    RETURN 0;
END;
