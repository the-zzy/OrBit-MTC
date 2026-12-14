
-- =============================================
-- 3. LineExceptionConfig DeleteData - 删除数据
-- =============================================
CREATE PROCEDURE [dbo].[LineExceptionConfigDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        
        -- 初始化
        SET @I_ReturnMessage = '';
        
        -- 检查主键
        IF LTRIM(@I_PKId) = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;
        
        -- 检查记录是否存在
        IF NOT EXISTS (SELECT 1 FROM LineExceptionConfig WITH(NOLOCK) WHERE LineExceptionConfigId = @I_PKId)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:记录不存在';
            RETURN -1;
        END;
        
        -- 删除前记录修改历史
        DECLARE @FieldsChanged NVARCHAR(MAX);
        EXEC SysGetTableFieldsCombine 'LineExceptionConfig', @I_PKId, @FieldsChanged OUTPUT;
        
        -- 物理删除
        DELETE FROM LineExceptionConfig WHERE LineExceptionConfigId = @I_PKId;
        
        -- 写入修改历史
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = 'LineExceptionConfig',
            @TablePKId = @I_PKId,
            @ModifyType = 'Delete',
            @UserName = @I_OrBitUserName,
            @ModifyHistory = @FieldsChanged;
        
        SET @I_ReturnMessage = N'ServerMessage:删除成功';
        RETURN 0;
        
    END TRY
    BEGIN CATCH
        -- 记录异常到 SqlProcedureIssueLog
        DECLARE @ErrorMessage NVARCHAR(MAX) = ERROR_MESSAGE();
        DECLARE @ErrorLine INT = ERROR_LINE();
        DECLARE @ErrorNumber INT = ERROR_NUMBER();
        DECLARE @ErrorProcedure NVARCHAR(128) = ERROR_PROCEDURE();
        
        INSERT INTO SqlProcedureIssueLog (
            ProcName,
            ErrMessage,
            ErrLine,
            ErrNumber,
            StepCode,
            ParamBrief,
            OrBitUserId,
            CreateDate
        )
        VALUES (
            @ErrorProcedure,
            @ErrorMessage,
            @ErrorLine,
            @ErrorNumber,
            '',
            '',
            @I_OrBitUserId,
            GETDATE()
        );
        
        SET @I_ReturnMessage = N'ServerMessage:删除失败 - ' + @ErrorMessage;
        RETURN -1;
    END CATCH
END;
