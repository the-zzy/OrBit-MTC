-- 基板正式。散件订单子页「配载差异」详情。
-- 订单主键走 @I_ParentPKId。点中一行时 @I_PKId 只用来收窄这一行。

IF OBJECT_ID(N'dbo.KDOrderLoadDiffMainView', N'P') IS NOT NULL
    DROP PROCEDURE dbo.KDOrderLoadDiffMainView;
GO

CREATE PROCEDURE [dbo].[KDOrderLoadDiffMainView]
    @I_PKId CHAR(12) = '',
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_ParentPKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        IF ISNULL(@I_ParentPKId, '') = '' AND ISNULL(@I_PKId, '') <> ''
        BEGIN
            SET @I_ParentPKId = '';
            SELECT TOP 1 @I_ParentPKId = t.KDOrderInfoId
            FROM dbo.KDOrderLoadedItem AS t
            WHERE t.KDBoxItemId = @I_PKId;

            IF ISNULL(@I_ParentPKId, '') = ''
                SET @I_ParentPKId = @I_PKId;
        END

        DECLARE @ReturnValue INT;
        EXEC @ReturnValue = dbo.KDOrderLoadDiffTreeView
            @I_ReturnMessage = @I_ReturnMessage OUTPUT,
            @I_PKId = @I_PKId,
            @I_ParentPKId = @I_ParentPKId;

        RETURN @ReturnValue;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId, CreateDate
        )
        VALUES (
            N'KDOrderLoadDiffMainView', N'SQL_EXCEPTION', N'CATCH',
            N'配载差异详情异常',
            @ErrNum, @ErrLine, @ErrMsg, '', GETDATE()
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END
GO
