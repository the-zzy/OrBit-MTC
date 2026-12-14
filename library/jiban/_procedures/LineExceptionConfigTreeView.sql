
-- =============================================
-- 4. LineExceptionConfig TreeView - 列表查询
-- =============================================
CREATE PROCEDURE [dbo].[LineExceptionConfigTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_FiltCondition NVARCHAR(MAX) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    
    -- 当 SaveData 执行完成后刷新单行时执行
    IF @I_PKId <> ''
    BEGIN
        SELECT 
            LineExceptionConfigId,
            c.WorkcenterName,
            ConfigType,
            ExceptionEquipment,
			b.PersonName AS 责任人,
            a.PersonName AS 责任人上级,
            IsActive,
            Remark
        FROM LineExceptionConfig WITH(NOLOCK)
			LEFT JOIN dbo.PersonInfo a ON  HandlerUserId=a.PersonInfoId
	LEFT JOIN dbo.PersonInfo b ON  LineExceptionConfig.CreateUserId=b.PersonInfoId
	LEFT JOIN dbo.Workcenter c ON c.WorkcenterId = LineExceptionConfig.WorkcenterId
        WHERE LineExceptionConfigId = @I_PKId;
        RETURN 0;
    END;
    
    -- 返回所有数据（过滤已删除的记录，如果有 IsCancel 字段）
 SELECT 
            LineExceptionConfigId,
            c.WorkcenterName,
            ConfigType,
            ExceptionEquipment,
			b.PersonName AS 责任人,
            a.PersonName AS 责任人上级,
            IsActive,
            Remark
        FROM LineExceptionConfig WITH(NOLOCK)
			LEFT JOIN dbo.PersonInfo a ON  HandlerUserId=a.PersonInfoId
	LEFT JOIN dbo.PersonInfo b ON LineExceptionConfig.CreateUserId=b.PersonInfoId
	LEFT JOIN dbo.Workcenter c ON c.WorkcenterId = LineExceptionConfig.WorkcenterId
    
    RETURN 0;
END;
