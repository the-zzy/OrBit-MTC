
--**==================================================------
--****************************************************------
--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新
--****************************************************------
--**==================================================------

-- =============================================
-- Author:      <工号>
-- Create date: 2026-05-19
-- Description: LineException 线体异常记录 - 逻辑删除
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineExceptionDeleteData]
    @I_ReturnMessage NVARCHAR(MAX)  = '' OUTPUT,
    @I_LanguageId    CHAR(1)        = '1',
    @I_PlugInCommand VARCHAR(5)     = '',
    @I_OrBitUserId   CHAR(12)       = '',
    @I_OrBitUserName NVARCHAR(100)  = '',
    @I_ResourceId    CHAR(12)       = '',
    @I_ResourceName  NVARCHAR(100)  = '',
    @I_PKId          CHAR(12)       = '',
    @I_ParentPKId    CHAR(12)       = '',
    @I_Parameter     NVARCHAR(100)  = ''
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
        IF NOT EXISTS (SELECT 1 FROM dbo.LineException WHERE LineExceptionId = @I_PKId)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:记录不存在';
            RETURN -1;
        END;

        -- 删除前记录修改历史
        DECLARE @FieldsChanged NVARCHAR(MAX);
        EXEC SysGetTableFieldsCombine 'LineException', @I_PKId, @FieldsChanged OUTPUT;

        -- 逻辑删除
        UPDATE dbo.LineException SET
            IsCancel   = 1,
            ModifyDate = GETDATE()
        WHERE LineExceptionId = @I_PKId;

        -- 写入修改历史
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName    = 'LineException',
            @TablePKId     = @I_PKId,
            @ModifyType    = 'Delete',
            @UserName      = @I_OrBitUserName,
            @ModifyHistory = @FieldsChanged;

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum  INT            = ERROR_NUMBER();
        DECLARE @ErrLine INT            = ERROR_LINE();
        DECLARE @ErrMsg  NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            'LineExceptionDeleteData', N'SQL_EXCEPTION', N'CATCH',
            N'线体异常记录删除异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = 'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
