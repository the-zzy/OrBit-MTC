
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.17>
-- Description:       SMT托盘治具验收单删除（逻辑作废）
-- =============================================
CREATE PROCEDURE [dbo].[SMTPalletFixtureAcceptDeleteData]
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
        SET @I_ReturnMessage = N'';

        IF LTRIM(RTRIM(ISNULL(@I_PKId, N''))) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

        IF NOT EXISTS (SELECT 1 FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK) WHERE SMTPalletFixtureAcceptId = @I_PKId AND IsCancel = 0)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:记录不存在或已删除';
            RETURN -1;
        END;

        DECLARE @FieldsChanged NVARCHAR(MAX);
        EXEC dbo.SysGetTableFieldsCombine N'SMTPalletFixtureAccept', @I_PKId, @FieldsChanged OUTPUT;

        UPDATE dbo.SMTPalletFixtureAccept SET IsCancel = 1, ModifyDate = GETDATE() WHERE SMTPalletFixtureAcceptId = @I_PKId;

        EXEC dbo.SysWriteInModifyHistory @ObjectName = N'SMTPalletFixtureAccept', @TablePKId = @I_PKId,
            @ModifyType = N'Delete', @UserName = @I_OrBitUserName, @ModifyHistory = @FieldsChanged;

        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        INSERT INTO dbo.SqlProcedureIssueLog (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'SMTPalletFixtureAcceptDeleteData', N'SQL_EXCEPTION', N'CATCH', N'托盘治具验收单删除异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId);
        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
