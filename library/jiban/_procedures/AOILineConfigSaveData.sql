
-- =============================================
-- 2. AOILineConfig SaveData - 保存数据（新增/更新）
-- =============================================
CREATE PROCEDURE [dbo].[AOILineConfigSaveData]
    -- 系统固定接口参数
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_IsNewRow BIT = 0 OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_SourcePKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = '',
    
    -- 业务字段参数
    @AOILine NVARCHAR(100) = '',
    @BasePath NVARCHAR(500) = '',
    @IsEnabled BIT = 1,
    @Remark NVARCHAR(500) = '',
	@AOILineConfigId CHAR(12)=''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        
        -- 初始化输出参数
        SET @I_ReturnMessage = '';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = '';
        
        -- 修改历史记录变量
        DECLARE @ModifyObject NVARCHAR(50) = 'AOILineConfig';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);
        
        -- 检查主键
        IF LTRIM(@I_PKId) = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;
        
        -- 业务规则验证：AOILine 不能为空
        IF LTRIM(@AOILine) = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:AOI线体不能为空';
            SET @I_ExceptionFieldName = 'AOILine';
            RETURN -1;
        END;
        
        -- 业务规则验证：检查 AOILine 唯一性
        IF EXISTS (
            SELECT 1 
            FROM AOILineConfig WITH(NOLOCK)
            WHERE AOILine = @AOILine 
                AND AOILineConfigId <> @I_PKId
                AND IsCancel = 0
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:AOI线体 [' + @AOILine + N'] 已存在';
            SET @I_ExceptionFieldName = 'AOILine';
            RETURN -1;
        END;
        
        -- 判断新增还是更新
        IF NOT EXISTS (SELECT 1 FROM AOILineConfig WITH(NOLOCK) WHERE AOILineConfigId = @I_PKId)
        BEGIN
            -- 新增记录
            INSERT INTO AOILineConfig (
                AOILineConfigId,
                AOILine,
                BasePath,
                IsEnabled,
                Remark,
                CreateDate,
                ModifyDate,
                IsCancel
            )
            VALUES (
                @I_PKId,
                @AOILine,
                @BasePath,
                @IsEnabled,
                @Remark,
                GETDATE(),
                GETDATE(),
                0
            );
            
            SET @I_IsNewRow = 1;
            SET @ModifyType = 'Insert';
            
            -- 获取新增后的字段值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            -- 更新前获取旧值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;
            
            -- 更新记录
            UPDATE AOILineConfig SET
                AOILine = @AOILine,
                BasePath = @BasePath,
                IsEnabled = @IsEnabled,
                Remark = @Remark,
                ModifyDate = GETDATE()
            WHERE AOILineConfigId = @I_PKId;
            
            SET @ModifyType = 'Update';
            
            -- 更新后获取新值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
            
            -- 对比差异
            EXEC SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;
        END;
        
        -- 写入修改历史（只有变化时才写入）
        IF @FieldsChanged <> ''
        BEGIN
            EXEC [dbo].[SysWriteInModifyHistory]
                @ObjectName = @ModifyObject,
                @TablePKId = @I_PKId,
                @ModifyType = @ModifyType,
                @UserName = @I_OrBitUserName,
                @ModifyHistory = @FieldsChanged;
        END;
        
        SET @I_ReturnMessage = N'ServerMessage:保存成功';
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
        
        SET @I_ReturnMessage = N'ServerMessage:保存失败 - ' + @ErrorMessage;
        RETURN -1;
    END CATCH
END;
