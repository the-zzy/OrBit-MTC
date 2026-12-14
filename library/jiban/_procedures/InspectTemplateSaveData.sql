
 

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       SMT验收模板保存
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateSaveData]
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
    @InspectTemplateId CHAR(12) = '',          -- 模板主键
    @TemplateCode VARCHAR(30) = '',            -- 模板编码
    @TemplateName NVARCHAR(100) = '',          -- 模板名称
    @FormNo VARCHAR(30) = '',                  -- 表格编号
    @FormVersion VARCHAR(20) = '',             -- 表格版本
    @NoPrefix VARCHAR(10) = '',                -- 单号前缀
    @PassText NVARCHAR(20) = N'合格',          -- 合格显示
    @FailText NVARCHAR(20) = N'不合格',        -- 不合格显示
    @IsActive BIT = 1,                         -- 是否启用
    @CreateDate DATETIME = NULL,               -- 创建时间
    @ModifyDate DATETIME = NULL,               -- 修改时间
    @IsCancel BIT = 0                          -- 是否作废
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = N'';

        DECLARE @ModifyObject NVARCHAR(50) = N'InspectTemplate';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);

        SET @TemplateCode = LTRIM(RTRIM(ISNULL(@TemplateCode, N'')));
        SET @TemplateName = LTRIM(RTRIM(ISNULL(@TemplateName, N'')));
        SET @NoPrefix = LTRIM(RTRIM(ISNULL(@NoPrefix, N'')));
        SET @PassText = LTRIM(RTRIM(ISNULL(@PassText, N'')));
        SET @FailText = LTRIM(RTRIM(ISNULL(@FailText, N'')));

        IF LTRIM(@I_PKId) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

        IF @TemplateCode = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:模板编码不能为空';
            SET @I_ExceptionFieldName = N'TemplateCode';
            RETURN -1;
        END;

        IF @TemplateName = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:模板名称不能为空';
            SET @I_ExceptionFieldName = N'TemplateName';
            RETURN -1;
        END;

        IF @NoPrefix = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:单号前缀不能为空';
            SET @I_ExceptionFieldName = N'NoPrefix';
            RETURN -1;
        END;

        IF @PassText = N'' SET @PassText = N'合格';
        IF @FailText = N'' SET @FailText = N'不合格';

        IF EXISTS (
            SELECT 1 FROM dbo.InspectTemplate WITH (NOLOCK)
            WHERE TemplateCode = @TemplateCode AND IsCancel = 0 AND InspectTemplateId <> @I_PKId
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:模板编码已存在';
            SET @I_ExceptionFieldName = N'TemplateCode';
            RETURN -1;
        END;

        IF NOT EXISTS (SELECT 1 FROM dbo.InspectTemplate WITH (NOLOCK) WHERE InspectTemplateId = @I_PKId)
        BEGIN
            INSERT INTO dbo.InspectTemplate (
                InspectTemplateId, TemplateCode, TemplateName, FormNo, FormVersion,
                NoPrefix, PassText, FailText, IsActive, CreateDate, ModifyDate, IsCancel
            )
            VALUES (
                @I_PKId, @TemplateCode, @TemplateName, @FormNo, @FormVersion,
                @NoPrefix, @PassText, @FailText, @IsActive, GETDATE(), GETDATE(), 0
            );
            SET @I_IsNewRow = 1;
            SET @ModifyType = N'Insert';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;
            UPDATE dbo.InspectTemplate
            SET TemplateCode = @TemplateCode,
                TemplateName = @TemplateName,
                FormNo = @FormNo,
                FormVersion = @FormVersion,
                NoPrefix = @NoPrefix,
                PassText = @PassText,
                FailText = @FailText,
                IsActive = @IsActive,
                ModifyDate = GETDATE()
            WHERE InspectTemplateId = @I_PKId;
            SET @ModifyType = N'Update';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
            EXEC dbo.SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;
        END;

        IF ISNULL(@FieldsChanged, N'') <> N''
            EXEC dbo.SysWriteInModifyHistory @ObjectName = @ModifyObject, @TablePKId = @I_PKId,
                @ModifyType = @ModifyType, @UserName = @I_OrBitUserName, @ModifyHistory = @FieldsChanged;

        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        INSERT INTO dbo.SqlProcedureIssueLog (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'InspectTemplateSaveData', N'SQL_EXCEPTION', N'CATCH', N'验收模板保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId);
        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;


