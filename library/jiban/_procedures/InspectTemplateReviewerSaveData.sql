
 

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       模板主管保存
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateReviewerSaveData]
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
    @InspectTemplateReviewerId CHAR(12) = '',  -- 主管配置主键
    @InspectTemplateId CHAR(12) = '',          -- 模板主键
    @ReviewerCode NVARCHAR(100) = '',          -- 主管工号
    @ReviewerName NVARCHAR(100) = '',          -- 主管姓名
    @Seq INT = 0,                              -- 序号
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

        DECLARE @ModifyObject NVARCHAR(50) = N'InspectTemplateReviewer';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);

        IF LTRIM(@I_PKId) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

        IF LTRIM(RTRIM(ISNULL(@InspectTemplateId, N''))) = N''
            SET @InspectTemplateId = @I_ParentPKId;

        SET @ReviewerCode = LTRIM(RTRIM(ISNULL(@ReviewerCode, N''))); 

        IF LTRIM(RTRIM(@InspectTemplateId)) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请先选择模板';
            SET @I_ExceptionFieldName = N'InspectTemplateId';
            RETURN -1;
        END;

        IF @ReviewerCode = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:主管工号不能为空';
            SET @I_ExceptionFieldName = N'ReviewerCode';
            RETURN -1;
        END;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.SysUser WITH (NOLOCK)
            WHERE EmployeeNo = @ReviewerCode AND ISNULL(IsCancel, 0) = 0 AND ISNULL(IsActivity, 0) = 1
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:主管工号在 SysUser.EmployeeNo 中不存在或已停用';
            SET @I_ExceptionFieldName = N'ReviewerCode';
            RETURN -1;
        END;
 
        IF EXISTS (
            SELECT 1 FROM dbo.InspectTemplateReviewer WITH (NOLOCK)
            WHERE InspectTemplateId = @InspectTemplateId AND ReviewerCode = @ReviewerCode
              AND IsCancel = 0 AND InspectTemplateReviewerId <> @I_PKId
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:该主管已配置在此模板';
            SET @I_ExceptionFieldName = N'ReviewerCode';
            RETURN -1;
        END;

        IF NOT EXISTS (SELECT 1 FROM dbo.InspectTemplateReviewer WITH (NOLOCK) WHERE InspectTemplateReviewerId = @I_PKId)
        BEGIN
            INSERT INTO dbo.InspectTemplateReviewer (
                InspectTemplateReviewerId, InspectTemplateId, ReviewerCode, Seq, CreateDate, ModifyDate, IsCancel
            )
            VALUES (@I_PKId, @InspectTemplateId, @ReviewerCode, @Seq, GETDATE(), GETDATE(), 0);
            SET @I_IsNewRow = 1;
            SET @ModifyType = N'Insert';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;
            UPDATE dbo.InspectTemplateReviewer
            SET ReviewerCode = @ReviewerCode,  Seq = @Seq, ModifyDate = GETDATE()
            WHERE InspectTemplateReviewerId = @I_PKId;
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
        VALUES (N'InspectTemplateReviewerSaveData', N'SQL_EXCEPTION', N'CATCH', N'模板主管保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId);
        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;


