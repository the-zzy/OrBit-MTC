--**==================================================------
--****************************************************------
--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新
--****************************************************------
--**==================================================------

-- =============================================
-- 1. AOILineConfig MainView - 查询单条记录
-- =============================================
CREATE PROCEDURE [dbo].[AOILineConfigMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    
    SELECT 
        AOILineConfigId,
        AOILine,
        BasePath,
        IsEnabled,
        Remark
    FROM AOILineConfig WITH(NOLOCK)
    WHERE AOILineConfigId = @I_PKId;
    
    RETURN 0;
END;
